# frozen_string_literal: true

require "fileutils"
require "json"
require "open3"
require "time"
require_relative "../../ephem"
require_relative "validate_accuracy"
require_relative "validate_testpo"

module Ephem
  module Tasks
    class AccuracyReport
      SCHEMA_VERSION = 1
      ROOT = File.expand_path("../../..", __dir__)
      PATH = File.join(ROOT, "tmp/accuracy/report.json")
      DEPENDENCIES = %w[zlib].freeze
      JPLEPHEM_URL = "https://pypi.org/project/jplephem/"
      TESTPO_URL = "https://ftp.imcce.fr/pub/ephem/planets/"

      def initialize(generated_at: Time.now.utc)
        @generated_at = generated_at
        @checks = []
        @finished = false
      end

      def add_jplephem(kernel, comparisons, errors: {})
        add(
          name: "jplephem_#{kernel}",
          description: jplephem_description(kernel),
          reference: {
            name: "jplephem",
            url: JPLEPHEM_URL,
            fixture: relative(
              ValidateAccuracy.csv_file_path(
                date: "2000", kernel: kernel, target: "*"
              )
            )
          },
          configuration: {
            kernel: relative(ValidateAccuracy.kernel_path(kernel)),
            center: body_name(ValidateAccuracy::CENTER),
            timescale: "TDB"
          },
          results: comparisons.flat_map(&:results).sort_by(&:body),
          errors: errors.map do |target, error|
            [target && "target #{target}", error_message(error)].compact.join(": ")
          end
        )
      end

      def add_testpo(kernel, comparison)
        add(
          name: "testpo_#{kernel}",
          description: testpo_description(kernel),
          reference: {
            name: "IMCCE testpo",
            url: TESTPO_URL,
            fixture: relative(ValidateTestpo.testpo_path(kernel))
          },
          configuration: {
            kernel: relative(ValidateTestpo.kernel_path(kernel)),
            timescale: "TDB"
          },
          results: comparison.results
        )
      end

      def add_testpo_error(kernel, error)
        add_error("testpo_#{kernel}", testpo_description(kernel), error)
      end

      def finish
        @finished = true
      end

      def passed?
        @finished && @checks.all? { |check| check[:within_tolerance] }
      end

      def to_h
        {
          schema_version: SCHEMA_VERSION,
          generated_at: @generated_at.iso8601,
          complete: @finished && @checks.none? { |check| check.key?(:error) },
          subject: {
            name: "ephem",
            version: Ephem::VERSION,
            commit: commit,
            dirty: dirty?,
            ruby: RUBY_VERSION,
            dependencies: DEPENDENCIES.to_h do |name|
              [name, Gem.loaded_specs[name]&.version&.to_s]
            end
          },
          checks: @checks
        }
      end

      def write(path = PATH)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, JSON.pretty_generate(to_h) + "\n")
        path
      end

      private

      def add(name:, description:, reference:, configuration:, results:, errors: [])
        check = {
          name: name,
          description: description,
          reference: reference,
          configuration: configuration,
          within_tolerance: errors.empty? && results.any? &&
            results.all?(&:within_tolerance?),
          results: results.map { |result| result_for(result) }
        }
        check[:error] = errors.join("\n") if errors.any?
        @checks << check
      end

      def add_error(name, description, error)
        @checks << {
          name: name,
          description: description,
          error: error_message(error)
        }
      end

      def error_message(error)
        "#{error.class}: #{error.message}"
      end

      def jplephem_description(kernel)
        "#{display_name(kernel)} against jplephem, every day from 2000 to " \
          "2050, relative to the Solar System Barycenter"
      end

      def testpo_description(kernel)
        "#{display_name(kernel)} against the IMCCE testpo file, 2000 to " \
          "2050, grouped by target body over every center of the file"
      end

      def result_for(result)
        {
          body: body_name(result.body),
          naif_id: result.body,
          count: result.count,
          within_tolerance: result.within_tolerance?,
          quantities: result.quantities.transform_values do |quantity|
            {
              unit: quantity.unit,
              per_component: true,
              max: significant(quantity.statistics.max),
              rms: significant(quantity.statistics.rms),
              p99: significant(quantity.statistics.p99),
              tolerance: quantity.tolerance
            }
          end
        }
      end

      def body_name(naif_id)
        Core::Constants::Bodies.constants
          .find { |name| Core::Constants::Bodies.const_get(name) == naif_id }
          .to_s
          .downcase
      end

      def display_name(kernel)
        kernel.sub(/\A[a-z]+/, &:upcase)
      end

      def significant(value)
        Float(format("%.6g", value)) if value&.finite?
      end

      def commit
        ENV.fetch("ACCURACY_COMMIT") { git("rev-parse", "HEAD")&.strip }
      end

      def dirty?
        status = git("status", "--porcelain")
        !status.nil? && !status.empty?
      end

      def git(*arguments)
        output, status = Open3.capture2(
          "git", *arguments,
          chdir: ROOT,
          err: File::NULL
        )
        output if status.success?
      rescue SystemCallError
        nil
      end

      def relative(path)
        path.delete_prefix("#{ROOT}/")
      end
    end
  end
end

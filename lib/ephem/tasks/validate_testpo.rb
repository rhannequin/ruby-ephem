# frozen_string_literal: true

require_relative "../../ephem"
require_relative "comparison"

module Ephem
  module Tasks
    class ValidateTestpo
      KERNELS = {
        "inpop21a" => {
          kernel: "kernels/inpop21a_excerpt.bsp",
          testpo: "data/testpo.INPOP21A_TDB"
        }
      }.freeze

      ASTRONOMICAL_UNIT_KM = 149_597_870.7
      TOLERANCE = 1e-13
      REPORTED_FAILURES_COUNT = 10

      TESTPO_BODIES = {
        1 => Core::Constants::Bodies::MERCURY_BARYCENTER,
        2 => Core::Constants::Bodies::VENUS_BARYCENTER,
        3 => Core::Constants::Bodies::EARTH,
        4 => Core::Constants::Bodies::MARS_BARYCENTER,
        5 => Core::Constants::Bodies::JUPITER_BARYCENTER,
        6 => Core::Constants::Bodies::SATURN_BARYCENTER,
        7 => Core::Constants::Bodies::URANUS_BARYCENTER,
        8 => Core::Constants::Bodies::NEPTUNE_BARYCENTER,
        9 => Core::Constants::Bodies::PLUTO_BARYCENTER,
        10 => Core::Constants::Bodies::MOON,
        11 => Core::Constants::Bodies::SUN,
        12 => Core::Constants::Bodies::SOLAR_SYSTEM_BARYCENTER,
        13 => Core::Constants::Bodies::EARTH_MOON_BARYCENTER
      }.freeze

      VELOCITY_COMPONENTS = (4..6)

      Row = Struct.new(
        :line,
        :julian_date,
        :target,
        :center,
        :component,
        :expected_value,
        keyword_init: true
      )

      def self.run(kernel:)
        new(kernel_path: kernel_path(kernel), testpo_path: testpo_path(kernel))
          .run
      end

      def self.kernel_path(kernel)
        File.join(__dir__, KERNELS.fetch(kernel).fetch(:kernel))
      end

      def self.testpo_path(kernel)
        File.join(__dir__, KERNELS.fetch(kernel).fetch(:testpo))
      end

      def initialize(kernel_path:, testpo_path:)
        @kernel_path = kernel_path
        @testpo_path = testpo_path
      end

      def run
        rows = testpo_rows
        errors = Hash.new { |hash, target| hash[target] = {position: [], velocity: []} }
        failures = []

        SPK.open(@kernel_path) do |spk|
          rows.each do |row|
            error = (computed_value(spk, row) - row.expected_value).abs
            kind = velocity?(row) ? :velocity : :position
            errors[TESTPO_BODIES.fetch(row.target)][kind] << error
            failures << [row, error] if error > TOLERANCE
          end
        end

        comparison = Comparison.new(results(errors))
        puts report(rows.size, failures, comparison)
        comparison
      end

      private

      def testpo_rows
        File.foreach(@testpo_path)
          .drop_while { |line| !line.start_with?("EOT") }
          .drop(1)
          .map { |line| parse_row(line) }
      end

      def parse_row(line)
        _ephemeris, _date, julian_date, target, center, component, value =
          line.split
        Row.new(
          line: line.strip,
          julian_date: Float(julian_date),
          target: Integer(target),
          center: Integer(center),
          component: Integer(component),
          expected_value: Float(value)
        )
      end

      def computed_value(spk, row)
        state = spk.state_at(
          target: TESTPO_BODIES.fetch(row.target),
          center: TESTPO_BODIES.fetch(row.center),
          tdb: row.julian_date
        )
        components = state.position.to_a + state.velocity.to_a
        components.fetch(row.component - 1) / ASTRONOMICAL_UNIT_KM
      end

      def velocity?(row)
        VELOCITY_COMPONENTS.cover?(row.component)
      end

      def results(errors)
        errors.sort.map do |body, kinds|
          Comparison::Result.new(
            body: body,
            count: kinds.values.sum(&:size),
            quantities: {
              position: quantity("au", kinds[:position]),
              velocity: quantity("au/d", kinds[:velocity])
            }
          )
        end
      end

      def quantity(unit, errors)
        Comparison::Quantity.new(
          unit: unit,
          statistics: Comparison::Statistics.from(errors),
          tolerance: TOLERANCE
        )
      end

      def report(rows_count, failures, comparison)
        title = File.basename(@testpo_path)
        lines = if failures.empty?
          ["#{rows_count} testpo validations passed (#{title})."]
        else
          [
            "#{failures.size} of #{rows_count} testpo validations failed " \
            "(#{title}), tolerance #{TOLERANCE}:",
            *failures.first(REPORTED_FAILURES_COUNT).map do |row, error|
              "  #{row.line} (error #{error})"
            end
          ]
        end
        lines << "Max position error (AU): #{max_error(comparison, :position)}"
        lines << "Max velocity error (AU/day): #{max_error(comparison, :velocity)}"
        lines.join("\n")
      end

      def max_error(comparison, kind)
        comparison.results
          .filter_map { |result| result.quantities.fetch(kind).statistics.max }
          .max || 0.0
      end
    end
  end
end

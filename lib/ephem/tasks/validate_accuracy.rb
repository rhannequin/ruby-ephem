# frozen_string_literal: true

require "csv"
require_relative "../../ephem"
require_relative "comparison"

module Ephem
  module Tasks
    class ValidateAccuracy
      KERNELS_DIR = "kernels/"
      CSV_FILE = "data/jplephem"

      KERNELS = {
        "de405" => "de405_excerpt",
        "de421" => "de421_excerpt",
        "de430t" => "de430t_excerpt",
        "de440s" => "de440s_excerpt"
      }.freeze

      CENTER = 0

      POSITION_ERROR_MARGIN = 0.0
      VELOCITY_ERROR_MARGIN = 0.000000002

      POSITION_KEYS = %i[dx dy dz].freeze
      VELOCITY_KEYS = %i[dvx dvy dvz].freeze

      def self.run(date:, kernel:, target:)
        new.run(date: date, kernel: kernel, target: target)
      end

      def self.kernel_path(kernel)
        File.join(__dir__, KERNELS_DIR, "#{KERNELS.fetch(kernel)}.bsp")
      end

      def self.csv_file_path(date:, kernel:, target:)
        File.join(__dir__, "#{CSV_FILE}_#{date}_#{kernel}_#{target}.csv")
      end

      def run(date:, kernel:, target:)
        @start_time = Time.now
        @start_date = date
        @kernel_name = kernel
        @target = target.to_i
        @errors = (POSITION_KEYS + VELOCITY_KEYS).to_h { |key| [key, []] }
        @failure = nil
        @validations_count = 0

        perform_task
        @end_time = Time.now

        puts @failure ? "Error occurred: #{@failure}\n#{max_errors_output}" : output
        Comparison.new([result])
      ensure
        @kernel&.close
      end

      private

      def perform_task
        ::CSV.foreach(csv_file_path, headers: true).each do |row|
          validate_row(row)
          @validations_count += 1
        end
      end

      def validate_row(row)
        julian_date = row["julian_date"].to_f
        state = kernel[CENTER, @target].compute_and_differentiate(julian_date)

        position_errors = component_errors(
          state.position, row.values_at("x", "y", "z")
        )
        velocity_errors = component_errors(
          state.velocity, row.values_at("vx", "vy", "vz")
        )
        record_errors(POSITION_KEYS, position_errors)
        record_errors(VELOCITY_KEYS, velocity_errors)

        if position_errors.any? { |error| error > POSITION_ERROR_MARGIN }
          @failure ||= failure_message("Position", julian_date)
        end

        if velocity_errors.any? { |error| error > VELOCITY_ERROR_MARGIN }
          @failure ||= failure_message("Velocity", julian_date)
        end
      end

      def component_errors(vector, expected_values)
        vector.to_a.zip(expected_values).map do |computed, expected|
          (expected.to_f - computed).abs
        end
      end

      def record_errors(keys, errors)
        keys.zip(errors).each { |key, error| @errors[key] << error }
      end

      def result
        Comparison::Result.new(
          body: @target,
          count: @validations_count,
          quantities: {
            position: quantity("km", POSITION_KEYS, POSITION_ERROR_MARGIN),
            velocity: quantity("km/d", VELOCITY_KEYS, VELOCITY_ERROR_MARGIN)
          }
        )
      end

      def quantity(unit, keys, tolerance)
        Comparison::Quantity.new(
          unit: unit,
          statistics: Comparison::Statistics.from(@errors.values_at(*keys).flatten),
          tolerance: tolerance
        )
      end

      def failure_message(quantity, julian_date)
        "#{quantity} error for #{@kernel_name} at #{julian_date} " \
          "with target #{@target}"
      end

      def kernel
        @kernel ||= Ephem::SPK.open(self.class.kernel_path(@kernel_name))
      end

      def csv_file_path
        self.class.csv_file_path(
          date: @start_date, kernel: @kernel_name, target: @target
        )
      end

      def output
        duration = (@end_time - @start_time).to_i
        title = "#{@kernel_name}/2000-2050/#{@target}"
        "#{@validations_count} validations passed (#{title}) " \
          "in #{duration} seconds.\n#{max_errors_output}"
      end

      def max_errors_output
        "Max position errors (km): #{format_errors(POSITION_KEYS)}\n" \
          "Max velocity errors (km/day): #{format_errors(VELOCITY_KEYS)}"
      end

      def format_errors(keys)
        keys.map { |key| "#{key}=#{@errors[key].max || 0}" }.join(", ")
      end
    end
  end
end

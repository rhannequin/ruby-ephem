# frozen_string_literal: true

module Ephem
  module Tasks
    class Comparison
      Statistics = Struct.new(:count, :max, :rms, :p99, keyword_init: true) do
        def self.from(errors)
          return new(count: 0) if errors.empty?

          sorted = errors.sort
          new(
            count: sorted.size,
            max: sorted.last,
            rms: Math.sqrt(sorted.sum { |error| error**2 } / sorted.size),
            p99: sorted[((sorted.size - 1) * 0.99).round]
          )
        end
      end

      Quantity = Struct.new(:unit, :statistics, :tolerance, keyword_init: true) do
        def within_tolerance?
          statistics.max.nil? || statistics.max <= tolerance
        end
      end

      Result = Struct.new(:body, :count, :quantities, keyword_init: true) do
        def within_tolerance?
          count.positive? && quantities.values.all?(&:within_tolerance?)
        end
      end

      attr_reader :results

      def initialize(results)
        @results = results
      end

      def passed?
        results.any? && results.all?(&:within_tolerance?)
      end
    end
  end
end

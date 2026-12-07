# frozen_string_literal: true

require "tmpdir"
require "ephem/tasks/validate_all"

RSpec.describe Ephem::Tasks::ValidateAll do
  describe "#run" do
    it "adds a jplephem check per kernel and a testpo check per kernel" do
      Dir.mktmpdir do |directory|
        report = report_in(directory)
        calls = []
        jplephem = lambda do |kernel, target|
          calls << [kernel, target]
          passing_comparison(Integer(target))
        end

        expect {
          described_class.new(
            report: report,
            jplephem: jplephem,
            testpo: ->(_kernel) { passing_comparison(301) },
            jplephem_kernels: %w[de405 de421],
            testpo_kernels: %w[inpop21a]
          ).run
        }.to output(/Accuracy report written to/).to_stdout

        data = JSON.parse(File.read(report_path(directory)))
        expect(data["checks"].map { |check| check["name"] })
          .to eq(%w[jplephem_de405 jplephem_de421 testpo_inpop21a])
        expect(data["checks"].first["results"].size).to eq(10)
        expect(calls.size).to eq(20)
        expect(data["complete"]).to be true
        expect(report.passed?).to be true
      end
    end

    it "records the targets that raised without losing the others" do
      Dir.mktmpdir do |directory|
        report = report_in(directory)
        jplephem = lambda do |_kernel, target|
          raise Ephem::Error, "target #{target}" if target == "7"

          passing_comparison(Integer(target))
        end

        expect {
          described_class.new(
            report: report,
            jplephem: jplephem,
            testpo: ->(_kernel) { raise Ephem::Error, "testpo" },
            jplephem_kernels: %w[de405],
            testpo_kernels: %w[inpop21a]
          ).run
        }.to output.to_stdout

        jplephem_check, testpo_check = report.to_h[:checks]
        expect(jplephem_check[:results].size).to eq(9)
        expect(jplephem_check[:error]).to eq("target 7: Ephem::Error: target 7")
        expect(testpo_check[:error]).to eq("Ephem::Error: testpo")
        expect(report.to_h[:complete]).to be false
        expect(report.passed?).to be false
      end
    end

    it "records an error for each kernel when the workers fail" do
      Dir.mktmpdir do |directory|
        report = report_in(directory)
        failing_map = ->(_items, &_block) { raise "worker died" }

        expect {
          described_class.new(
            report: report,
            map: failing_map,
            testpo: ->(_kernel) { passing_comparison(301) },
            jplephem_kernels: %w[de405 de421],
            testpo_kernels: %w[inpop21a]
          ).run
        }.to output(/Accuracy report written to/).to_stdout

        data = JSON.parse(File.read(report_path(directory)))
        expect(data["checks"].map { |check| check["name"] })
          .to eq(%w[jplephem_de405 jplephem_de421 testpo_inpop21a])
        expect(data["checks"].first(2).map { |check| check["error"] })
          .to eq(["RuntimeError: worker died"] * 2)
        expect(data["complete"]).to be false
      end
    end

    it "writes an incomplete report when the run itself fails" do
      Dir.mktmpdir do |directory|
        report = report_in(directory)
        allow(report).to receive(:finish).and_raise("interrupted")

        expect {
          described_class.new(
            report: report,
            jplephem: ->(_kernel, target) { passing_comparison(Integer(target)) },
            jplephem_kernels: %w[de405],
            testpo_kernels: []
          ).run
        }.to raise_error(RuntimeError, "interrupted")
          .and output(/Accuracy report written to/).to_stdout

        data = JSON.parse(File.read(report_path(directory)))
        expect(data["complete"]).to be false
      end
    end

    it "writes an incomplete report when the run is interrupted" do
      Dir.mktmpdir do |directory|
        report = report_in(directory)
        interrupted_map = ->(_items, &_block) { raise Interrupt }

        expect {
          described_class.new(
            report: report,
            map: interrupted_map,
            jplephem_kernels: %w[de405],
            testpo_kernels: []
          ).run
        }.to raise_error(Interrupt)
          .and output(/Accuracy report written to/).to_stdout

        data = JSON.parse(File.read(report_path(directory)))
        expect(data["complete"]).to be false
      end
    end

    it "keeps the original error when the report cannot be written" do
      report = Ephem::Tasks::AccuracyReport.new
      allow(report).to receive(:write).and_raise(Errno::EACCES, "report.json")
      allow(report).to receive(:finish).and_raise("interrupted")

      expect {
        described_class.new(
          report: report,
          jplephem: ->(_kernel, target) { passing_comparison(Integer(target)) },
          jplephem_kernels: %w[de405],
          testpo_kernels: []
        ).run
      }.to raise_error(RuntimeError, "interrupted")
        .and output(/Could not write the accuracy report/).to_stderr
    end
  end

  def report_in(directory)
    report = Ephem::Tasks::AccuracyReport.new
    path = report_path(directory)
    allow(report).to receive(:write).and_wrap_original do |write|
      write.call(path)
    end
    report
  end

  def report_path(directory)
    File.join(directory, "report.json")
  end

  def passing_comparison(body)
    Ephem::Tasks::Comparison.new([
      Ephem::Tasks::Comparison::Result.new(
        body: body,
        count: 1,
        quantities: {
          position: Ephem::Tasks::Comparison::Quantity.new(
            unit: "km",
            statistics: Ephem::Tasks::Comparison::Statistics.from([0.0]),
            tolerance: 0.0
          )
        }
      )
    ])
  end
end

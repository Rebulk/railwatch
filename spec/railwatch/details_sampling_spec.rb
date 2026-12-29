# frozen_string_literal: true

require "spec_helper"

# HeartbeatsController#heartbeat is railwatch_sample_details 0.0: no routine
# request keeps its children.
RSpec.describe "details sampling", type: :request do
  after { Railwatch.config.tail_sample_slow_ms = nil }

  def finish_command
    Railwatch.finish_execution(:command, group: "g", class: "Rake::Task", name: "demo", command: "rake demo", exit_code: 0)
  end

  it "records every routine request with its counters, and none of its children" do
    3.times { get "/heartbeat" }

    requests = railwatch_records(:request)
    expect(requests.size).to eq(3)
    expect(requests).to all(include(status_code: 200, details_omitted: be >= 2))
    expect(requests.last[:counters].to_s).to include("queries")
    expect(railwatch_records.map { |r| r[:t] }.uniq - %w[request user session]).to be_empty
  end

  it "says nothing about details on a request that kept them" do
    get "/widgets"

    expect(railwatch_records(:query)).not_to be_empty
    expect(railwatch_records(:request).sole).not_to have_key(:details_omitted)
  end

  %w[warning handled kept refused raised].each do |trouble|
    it "ships the whole tree of a #{trouble} request" do
      get "/heartbeat", params: { trouble: trouble }

      expect(railwatch_records(:query)).not_to be_empty
      expect(railwatch_records(:request).sole).not_to have_key(:details_omitted)
    end
  end

  it "ships the whole tree of a slow request" do
    Railwatch.config.tail_sample_slow_ms = 0.0
    get "/heartbeat"

    expect(railwatch_records(:query)).not_to be_empty
  end

  it "still ships nothing for a request that was sampled out altogether" do
    Railwatch.config.sample[:requests] = 0.0
    get "/heartbeat"

    expect(railwatch_records).to be_empty
  end

  # The record of an unhandled exception is written past the buffer.
  it "ships the whole tree of a job or command that raised" do
    Railwatch.start_execution(source: :command, sample_kind: :commands)
    Railwatch.sample_details(0.0)
    Widget.count
    Railwatch::Subscribers::Exceptions.capture(ArgumentError.new("kaboom"), handled: false, severity: :error)
    finish_command

    expect(railwatch_records(:query)).not_to be_empty
    expect(railwatch_records(:command).sole).not_to have_key(:details_omitted)
  end

  it "ships what a full buffer still holds when the warning came too late to fit" do
    Railwatch.start_execution(source: :command, sample_kind: :commands)
    Railwatch.sample_details(0.0)
    Widget.count
    allow(Railwatch.execution).to receive(:recording?).and_return(false)
    Railwatch::Subscribers::Logs.write("warn", "could not push")
    finish_command

    expect(railwatch_records(:query)).not_to be_empty
  end

  it "keeps a profile, which was picked to be kept, and says so" do
    Railwatch.start_execution(source: :command, sample_kind: :commands)
    Railwatch.sample_details(0.0)
    Widget.count
    Railwatch.record(:profile, profiler: "stackprof", samples: 1, stacks: "a 1")
    finish_command

    expect(railwatch_records(:profile).size).to eq(1)
    expect(railwatch_records(:query)).to be_empty
  end

  it "keeps a user entity, which means something without its request" do
    Railwatch.start_execution(source: :command, sample_kind: :commands)
    Railwatch.sample_details(0.0)
    Railwatch.record(:user, id: "7", name: "Ann")
    Railwatch.record(:log, level: "info", message: "routine", tags: [], context: "{}")
    finish_command

    expect(railwatch_records(:user).size).to eq(1)
    expect(railwatch_records(:log)).to be_empty
    expect(railwatch_records(:command).sole[:details_omitted]).to eq(1)
  end
end

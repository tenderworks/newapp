ENV["RAILS_ENV"] = "production"
ENV["SECRET_KEY_BASE"] = "test_secret_key_base_that_is_long_enough_for_production"

require_relative "config/environment"
require "stringio"

Rails.application.ractorize!

rack_app = Rails.application.app
ec = Rails.application.env_config
rt = Rails.application.routes

puts "rack_app shareable? #{Ractor.shareable?(rack_app)}"
puts "env_config shareable? #{Ractor.shareable?(ec)}"
puts "routes shareable? #{Ractor.shareable?(rt)}"

# Build a minimal Rack env without using Rack::MockRequest (which mutates class ivars)
def self.build_env(url, env_config, routes)
  uri = URI.parse(url)
  env = {
    "REQUEST_METHOD" => "GET",
    "SERVER_NAME" => uri.host || "localhost",
    "SERVER_PORT" => (uri.port || 80).to_s,
    "PATH_INFO" => uri.path || "/",
    "QUERY_STRING" => uri.query || "",
    "rack.version" => [2, 0],
    "rack.input" => StringIO.new(""),
    "rack.errors" => StringIO.new,
    "rack.multithread" => true,
    "rack.multiprocess" => false,
    "rack.run_once" => false,
    "rack.url_scheme" => uri.scheme || "http",
    "HTTP_HOST" => uri.host || "localhost",
    "SCRIPT_NAME" => "",
  }
  env.merge!(env_config)
  req = ActionDispatch::Request.new(env)
  req.routes = routes
  req.engine_script_name = req.script_name
  req.env
end

# Call directly from a worker Ractor — true parallelism
r1 = Ractor.new(rack_app, ec, rt) do |app, env_config, routes|
  uri = URI.parse("http://localhost/up")
  env = {
    "REQUEST_METHOD" => "GET",
    "SERVER_NAME" => uri.host,
    "SERVER_PORT" => uri.port.to_s,
    "PATH_INFO" => uri.path,
    "QUERY_STRING" => "",
    "rack.version" => [2, 0],
    "rack.input" => StringIO.new(""),
    "rack.errors" => StringIO.new,
    "rack.multithread" => true,
    "rack.multiprocess" => false,
    "rack.run_once" => false,
    "rack.url_scheme" => "http",
    "HTTP_HOST" => "localhost",
    "SCRIPT_NAME" => "",
  }
  env.merge!(env_config)
  req = ActionDispatch::Request.new(env)
  req.routes = routes
  req.engine_script_name = req.script_name
  s, _h, b = app.call(req.env)
  body = []
  b.each { |part| body << part }
  b.close if b.respond_to?(:close)
  [s, body.join]
end
r1_status, r1_body = r1.value
puts "Single Ractor:  status=#{r1_status} body_size=#{r1_body.size}"

# Multiple concurrent Ractors — all running in parallel
ractors = 5.times.map do |i|
  Ractor.new(rack_app, ec, rt, i) do |app, env_config, routes, idx|
    uri = URI.parse("http://localhost/up")
    env = {
      "REQUEST_METHOD" => "GET",
      "SERVER_NAME" => uri.host,
      "SERVER_PORT" => uri.port.to_s,
      "PATH_INFO" => uri.path,
      "QUERY_STRING" => "",
      "rack.version" => [2, 0],
      "rack.input" => StringIO.new(""),
      "rack.errors" => StringIO.new,
      "rack.multithread" => true,
      "rack.multiprocess" => false,
      "rack.run_once" => false,
      "rack.url_scheme" => "http",
      "HTTP_HOST" => "localhost",
      "SCRIPT_NAME" => "",
    }
    env.merge!(env_config)
    req = ActionDispatch::Request.new(env)
    req.routes = routes
    req.engine_script_name = req.script_name
    s, _h, b = app.call(req.env)
    b.close if b.respond_to?(:close)
    [idx, s]
  end
end

ractors.each do |r|
  idx, st = r.value
  puts "Ractor #{idx}:     status=#{st}"
end

puts "\nAll Ractor calls completed with true parallelism!"

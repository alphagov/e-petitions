class StripForwardedHost
  HEADERS = %w[HTTP_X_FORWARDED_HOST HTTP_FORWARDED].freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    HEADERS.each { |header| env.delete(header) }
    @app.call(env)
  end
end

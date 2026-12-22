# frozen_string_literal: true

module Commerce7
  # Everything a host app wires up once, in config/initializers/commerce7.rb
  # (see Commerce7::Generators::InstallGenerator for a starting template).
  # There's no default tenant/webhook/app credential source deliberately —
  # this gem never assumes Rails encrypted credentials over any other
  # secrets store, so a missing config surfaces as a clear error rather than
  # silently falling back to something the host never configured.
  class Configuration
    # The ActiveRecord class that includes Commerce7::TenantConcern.
    attr_accessor :tenant_class_name

    # -> { [webhook_username, webhook_password] } — HTTP Basic credentials
    # Commerce7 was configured (in its Developer Center) to send on the
    # Install/Uninstall URLs and the app-level Web Hook.
    attr_accessor :webhook_credentials

    # -> { [username, password] } — optional second pair, accepted alongside
    # webhook_credentials while a rotation is in progress. Ignored while
    # either value is blank. See the README's "Rotating credentials".
    attr_accessor :next_webhook_credentials

    # -> { [app_id, app_secret_key] } — the single app-wide Commerce7 API
    # credential pair (not per-tenant) used by Commerce7::Client.
    attr_accessor :app_credentials

    # -> { next_app_secret_key } — optional second App Secret Key.
    # Commerce7::Client tries it when Commerce7 answers 401 to the current
    # one, so a new key can be deployed before Commerce7 switches to it.
    # Ignored while blank. See the README's "Rotating credentials".
    attr_accessor :next_app_secret_key

    # ->(event_type:, success:, **kwargs) { ... } — called for every
    # security-relevant event this gem's controllers/jobs produce (auth
    # success/failure, activation/deactivation, webhook-driven mutation,
    # purge). Point this at your app's own audit-log write path (e.g.
    # `->(**kw) { AuditEvent.record!(**kw) }`) so Commerce7-driven events
    # land in the same trail as the rest of the app's.
    attr_accessor :audit

    # The Commerce7 API resources this app may read, e.g.
    # %w[club-membership order customer]: the first segment of an API path
    # ("order" in "order/123"). Commerce7::Client refuses any other resource
    # before sending a request, so an app can only reach what it declares,
    # and this list should match the scopes registered for the app in
    # Commerce7's Developer Center. nil (the default) allows every resource;
    # [] allows none.
    attr_reader :allowed_resources

    def allowed_resources=(resources)
      @allowed_resources = resources.nil? ? nil : Array(resources).map do |resource|
        resource = resource.to_s
        unless resource.match?(/\A[A-Za-z0-9_-]+\z/)
          raise ArgumentError, "Commerce7 allowed_resources entries are bare resource names like \"order\", got #{resource.inspect}"
        end

        resource
      end.freeze
    end

    def resource_allowed?(resource)
      allowed_resources.nil? || allowed_resources.include?(resource.to_s)
    end

    def initialize
      @tenant_class_name = "Tenant"
      @webhook_credentials = -> { raise_unconfigured!(:webhook_credentials) }
      @app_credentials = -> { raise_unconfigured!(:app_credentials) }
      @next_webhook_credentials = -> { [ nil, nil ] }
      @next_app_secret_key = -> { }
      @audit = ->(**) { }
    end

    def tenant_class
      tenant_class_name.constantize
    end

    private

    def raise_unconfigured!(setting)
      raise Commerce7::Error,
        "Commerce7.configuration.#{setting} is not set — configure it in config/initializers/commerce7.rb"
    end
  end
end

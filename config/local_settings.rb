# The environment variables that /settings can change. They are kept in .env.local, which git ignores.
# A variable from the shell wins, and so does one from .env if bin/dev has loaded it. Rails credentials come last.
module LocalSettings
  SECRETS = %w[OPENAI_API_KEY SANSKRIT_API_KEY].freeze
  KEYS = (SECRETS + %w[USE_REAL_GENAI TRANSLITERATION_API_URL]).freeze

  LOCK = Mutex.new

  class << self
    attr_accessor :file

    # Runs once at boot, when ENV holds nothing but the shell's variables.
    def load!
      @shell = KEYS.select { |key| ENV.key?(key) }
      apply(read)
    end

    # Returns the errors by variable. If there are any, nothing is saved.
    # A blank secret means "unchanged", because the page never shows the old one.
    def save(values, remove = [])
      values = values.to_h.slice(*KEYS - @shell - remove).transform_values { |value| value.to_s.strip }
      values.reject! { |key, value| value.empty? && SECRETS.include?(key) }
      errors = values.filter_map { |key, value| [ key, error(key, value) ] if error(key, value) }.to_h
      return errors if errors.any?

      LOCK.synchronize do
        write(read.except(*remove).merge(values).compact_blank)
        apply(read) # the same values as after a restart
      end
      errors
    end

    def source(key)
      if @shell.include?(key) then :shell
      elsif read.key?(key) then :saved
      elsif ENV[key].present? then :credentials
      end
    end

    private

    def error(key, value)
      return if value.empty?
      return "must not contain spaces or special characters" unless value.match?(/\A[!-~]+\z/)

      "must be an address like http://127.0.0.1:5001" if key == "TRANSLITERATION_API_URL" && !usable_address?(value)
    end

    # TransliterationService speaks plain HTTP and ignores a path.
    def usable_address?(value)
      value.match(%r{\Ahttp://[\w.-]+(:(?<port>\d+))?/?\z}) { |match| (match[:port] || 80).to_i.between?(1, 65_535) }
    end

    def read
      return {} unless file.exist?

      saved = file.readlines(chomp: true).filter_map { |line| line.split("=", 2) if line.include?("=") }.to_h.slice(*KEYS)
      saved.transform_values { |value| value.sub(/\A(["'])(.*)\1\z/, '\2') } # as foreman reads .env
    end

    def other_lines
      file.exist? ? file.readlines(chomp: true).reject { |line| KEYS.include?(line.split("=").first) } : []
    end

    # Renaming a finished file keeps the old settings if writing fails.
    def write(saved)
      temporary = Pathname("#{file}.new")
      temporary.delete if temporary.exist?
      temporary.write((other_lines + saved.map { |key, value| "#{key}=#{value}" }).join("\n") + "\n", perm: 0o600)
      temporary.rename(file)
    end

    def apply(saved)
      (KEYS - @shell).each { |key| ENV[key] = saved[key] || credential(key) }
    end

    def credential(key)
      Rails.application.credentials.dig(:openai, :api_key) if key == "OPENAI_API_KEY"
    end
  end
end

LocalSettings.file = Pathname(__dir__).join(Rails.env.test? ? "../tmp/test_settings" : "../.env.local")

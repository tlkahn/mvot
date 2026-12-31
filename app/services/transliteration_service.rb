# Service to interact with the Python transliteration API
class TransliterationService
  class TransliterationError < StandardError; end

  PORT_WAITS = 40 # seconds. macOS frees a port after 30

  def initialize(base_url: nil)
    @base_url = base_url || ENV.fetch("TRANSLITERATION_API_URL", "http://127.0.0.1:5001")
  end

  # Auto-detect the script of the given text
  # Returns the detected script name (e.g., "IAST", "Devanagari")
  def detect_script(text)
    response = post_json("/autodetect", { text: text })
    response["detected_script"]
  rescue StandardError => e
    Rails.logger.error "Script detection failed: #{e.message}"
    raise TransliterationError, "Failed to detect script: #{e.message}"
  end

  # Transliterate text from one script to another
  # Returns the transliterated text
  def transliterate(text, from:, to:)
    response = post_json("/transliterate", {
      text: text,
      from: from,
      to: to
    })
    response["transliterated"]
  rescue StandardError => e
    Rails.logger.error "Transliteration failed: #{e.message}"
    raise TransliterationError, "Failed to transliterate: #{e.message}"
  end

  # Check if the transliteration API is available
  def healthy?
    response = get_json("/health")
    response["status"] == "ok"
  rescue StandardError
    false
  end

  # Transliterate a file in place, creating a backup with the original script name
  # Backup format: ${basename}-${from}.${ext} (e.g., file-Devanagari.md)
  #
  # Usage:
  #   service = TransliterationService.new
  #   service.transliterate_file_in_place("path/to/file.md", from: "Devanagari", to: "IAST")
  #   # Creates backup: path/to/file-Devanagari.md
  #   # Overwrites original: path/to/file.md with IAST content
  def transliterate_file_in_place(file_path, from: "Devanagari", to: "IAST")
    unless File.exist?(file_path)
      raise TransliterationError, "File not found: #{file_path}"
    end

    content = File.read(file_path)
    transliterated_content = transliterate(content, from: from, to: to)

    # Create backup path: ${basename}-${from}.${ext}
    dir = File.dirname(file_path)
    basename = File.basename(file_path, ".*")
    ext = File.extname(file_path)
    backup_path = File.join(dir, "#{basename}-#{from}#{ext}")

    # Backup original file
    FileUtils.cp(file_path, backup_path)
    Rails.logger.info "Created backup: #{backup_path}"

    # Overwrite original with transliterated content
    File.write(file_path, transliterated_content)

    Rails.logger.info "Transliterated file in place from #{from} to #{to}: #{file_path}"
    { file_path: file_path, backup_path: backup_path }
  rescue StandardError => e
    Rails.logger.error "File transliteration in place failed: #{e.message}"
    raise TransliterationError, "Failed to transliterate file in place: #{e.message}"
  end

  # Transliterate a markdown file from one script to another
  # Reads the file, transliterates all text, and writes to output_path
  # By default, creates a new file with "_output" added before the extension
  #
  # Usage:
  #   service = TransliterationService.new
  #   service.transliterate_file("path/to/file.md", from: "Devanagari", to: "IAST")
  #   # Creates: path/to/file_output.md
  #
  #   service.transliterate_file("path/to/file.md", from: "Devanagari", to: "IAST", output_path: "path/to/custom.md")
  def transliterate_file(file_path, from:, to:, output_path: nil)
    unless File.exist?(file_path)
      raise TransliterationError, "File not found: #{file_path}"
    end

    content = File.read(file_path)
    transliterated_content = transliterate(content, from: from, to: to)

    # Generate default output path if not provided
    if output_path.nil?
      dir = File.dirname(file_path)
      basename = File.basename(file_path, ".*")
      ext = File.extname(file_path)
      output_path = File.join(dir, "#{basename}_output#{ext}")
    end

    File.write(output_path, transliterated_content)

    Rails.logger.info "Transliterated file from #{from} to #{to}: #{file_path} -> #{output_path}"
    output_path
  rescue StandardError => e
    Rails.logger.error "File transliteration failed: #{e.message}"
    raise TransliterationError, "Failed to transliterate file: #{e.message}"
  end

  private

  def post_json(path, payload)
    uri = URI.join(@base_url, path)
    http = Net::HTTP.new(uri.host, uri.port)
    http.read_timeout = 10
    http.open_timeout = 5

    request = Net::HTTP::Post.new(uri.path, "Content-Type" => "application/json")
    request.body = payload.to_json

    response = send_request(http, request)

    unless response.is_a?(Net::HTTPSuccess)
      raise TransliterationError, "API returned #{response.code}: #{response.body}"
    end

    JSON.parse(response.body)
  end

  # Each request uses a port of its own, which stays taken for a while. A long text can use up all of them.
  def send_request(http, request)
    waits = 0
    begin
      http.request(request)
    rescue Errno::EADDRNOTAVAIL
      raise if (waits += 1) > PORT_WAITS

      sleep 1
      retry
    end
  end

  def get_json(path)
    uri = URI.join(@base_url, path)
    http = Net::HTTP.new(uri.host, uri.port)
    http.read_timeout = 5
    http.open_timeout = 3

    request = Net::HTTP::Get.new(uri.path)
    response = send_request(http, request)

    unless response.is_a?(Net::HTTPSuccess)
      raise TransliterationError, "API returned #{response.code}: #{response.body}"
    end

    JSON.parse(response.body)
  end
end

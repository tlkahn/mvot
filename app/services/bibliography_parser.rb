# Service to parse BibTeX files and provide citation lookup
# Supports standard BibTeX format with common entry types
class BibliographyParser
  attr_reader :entries, :logs

  # Initialize with optional array of .bib file paths
  # @param bib_paths [Array<String, Pathname>] Paths to .bib files to load
  def initialize(bib_paths = [])
    @entries = {}
    @logs = []
    bib_paths.each { |path| load_bib_file(path) }
  end

  # Load and parse a BibTeX file
  # @param path [String, Pathname] Path to the .bib file
  def load_bib_file(path)
    path = Pathname.new(path) unless path.is_a?(Pathname)

    unless path.exist?
      log_warn("Bibliography file not found: #{path}")
      return
    end

    content = path.read
    parse_bibtex(content)
    log_info("Loaded bibliography file: #{path} (#{@entries.size} entries)")
  rescue StandardError => e
    log_error("Failed to load bibliography file #{path}: #{e.message}")
  end

  # Look up a citation by key
  # @param cite_key [String] The citation key (e.g., "smith2020")
  # @return [Hash, nil] The entry hash or nil if not found
  def lookup(cite_key)
    @entries[cite_key.to_s]
  end

  # Check if a citation key exists
  # @param cite_key [String] The citation key
  # @return [Boolean]
  def key_exists?(cite_key)
    @entries.key?(cite_key.to_s)
  end

  # Get all citation keys
  # @return [Array<String>]
  def all_keys
    @entries.keys
  end

  # Check if any bibliography entries are loaded
  # @return [Boolean]
  def any?
    @entries.any?
  end

  # Load all .bib files from the default bibliography directory
  # @return [BibliographyParser] self for chaining
  def self.load_default
    bib_dir = Rails.root.join("lib/bibliography")
    bib_files = Dir.glob(bib_dir.join("*.bib"))
    new(bib_files)
  end

  private

  # Parse BibTeX content and populate @entries
  # @param content [String] Raw BibTeX content
  def parse_bibtex(content)
    # Remove comments (lines starting with %)
    content = content.gsub(/^%.*$/, "")

    # Match BibTeX entries: @type{key, ... }
    # This regex handles nested braces in field values
    entry_pattern = /@(\w+)\s*\{\s*([^,]+)\s*,([^@]*?)\}(?=\s*(?:@|\z))/m

    content.scan(entry_pattern) do |match|
      entry_type = match[0].downcase
      cite_key = match[1].strip
      fields_raw = match[2]

      # Parse individual fields
      fields = parse_fields(fields_raw)
      fields[:type] = entry_type

      @entries[cite_key] = fields
    end
  end

  # Parse fields from a BibTeX entry body
  # @param fields_raw [String] The raw fields string (after the key)
  # @return [Hash] Parsed field name => value pairs
  def parse_fields(fields_raw)
    fields = {}

    # Match field = value pairs
    # Value can be:
    # - Quoted: "value"
    # - Braced: {value} (can contain nested braces)
    # - Unquoted: numeric values
    field_pattern = /(\w+)\s*=\s*(?:\{((?:[^{}]|\{[^{}]*\})*)\}|"([^"]*)"|(\d+))/

    fields_raw.scan(field_pattern) do |match|
      field_name = match[0].downcase.to_sym
      # Value is in match[1] (braced), match[2] (quoted), or match[3] (numeric)
      value = match[1] || match[2] || match[3]
      fields[field_name] = value&.strip if value
    end

    fields
  end

  def log_info(message)
    @logs << { level: :info, message: message }
    Rails.logger.info("[BibliographyParser] #{message}")
  end

  def log_warn(message)
    @logs << { level: :warn, message: message }
    Rails.logger.warn("[BibliographyParser] #{message}")
  end

  def log_error(message)
    @logs << { level: :error, message: message }
    Rails.logger.error("[BibliographyParser] #{message}")
  end
end

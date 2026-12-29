# What SQLite cannot do by itself: its LIKE ignores case for ASCII letters only, it sorts by bytes,
# and it knows REGEXP only as a word.
module SqliteFunctions
  DIACRITICS = /[\u0300-\u036f]/

  private

  def configure_connection
    super
    # Is the second text part of the first, in upper or lower case?
    define_function("contains", 2) { |text, part| text.to_s.downcase.include?(part.to_s.downcase) ? 1 : 0 }
    # text REGEXP pattern
    define_function("regexp", 2) { |pattern, text| Regexp.new(pattern).match?(text.to_s) ? 1 : 0 }
    # Puts "Śivasūtra" next to "Sivastotravali" and not after "Z".
    define_function("sort_key", 1) { |text| text&.unicode_normalize(:nfd)&.gsub(DIACRITICS, "")&.downcase }
  end

  def define_function(name, arity)
    @raw_connection.create_function(name, arity) { |function, *values| function.result = yield(*values) }
  end
end

ActiveSupport.on_load(:active_record_sqlite3adapter) { prepend SqliteFunctions }

# The note on a word (Item#notes): Markdown, sometimes after a block of YAML with fields. "sv" is the word as it stands in
# the verse, and "testt" lists passages to compare.
class WordNote
  attr_reader :fields, :text

  def initialize(item)
    @item = item
    @fields, @text = split(item.notes.to_s)
  end

  def word = fields["sv"] || fields["lemma"] || @item.iast.presence || @item.form
  def testimonia = fields["testt"]

  private

  def split(notes)
    return [ {}, notes ] unless notes.strip.start_with?("---")

    _, block, text = notes.split(/^---\s*$/, 3)
    fields = YAML.safe_load(block.to_s)
    fields.is_a?(Hash) ? [ fields, text.to_s.strip ] : [ {}, notes ]
  rescue Psych::Exception, ArgumentError => error # an ArgumentError comes from values such as "!!float abc"
    Rails.logger.warn "The fields of a word note cannot be read: #{error.message}"
    [ {}, notes ]
  end
end

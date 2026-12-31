# The text of a verse as the lines that a reader expects: each part on its own line, ended by dandas in the Indian
# scripts. The texts mark the end of a part with "/" or "|", or have dandas themselves.
module VerseLines
  DANDAS = { "devanagari" => %w[। ॥], "sharada" => %w[𑇅 𑇆] }.freeze
  # The end of a part. A space must follow it, because some texts have such a sign inside a word by mistake.
  SIGN = %r{(?:[/|।॥𑇅𑇆]+|(?<=\s)\.)(?!\S)}
  # The number of the verse stands between two signs, and belongs to the line before it
  PART = /(?<text>\S.*?)(?:(?<sign>\s*#{SIGN}(?:\s*(?<number>[\d०-९𑇐-𑇙.,-]+)\s*#{SIGN})?)|\z)\s*/m

  # A commentary uses the same signs for the end of a sentence. It has more or longer parts than a verse.
  MAX_PARTS = 3
  MAX_LENGTH = 100

  def self.of(text, script)
    parts = parts(text)
    danda, double_danda = DANDAS[script]
    return parts.map { |part| [ part[:text], part[:number] ].compact.join(" ") } unless danda

    last_danda = double_danda if parts.size.between?(2, MAX_PARTS) && parts.all? { |part| part[:text].length <= MAX_LENGTH }
    parts.map do |part|
      next part[0].rstrip if part[:sign]&.match?(/[।॥𑇅𑇆]/) # its own dandas

      ending = (last_danda if part.equal?(parts.last)) || (danda if part[:sign])
      [ part[:text], ending ].compact.join(" ")
    end
  end

  # Where the lines are in the text, without the signs after them
  def self.ranges(text) = parts(text).map { |part| part.begin(:text)...(part.end(:number) || part.end(:text)) }

  def self.parts(text) = text.to_s.rstrip.to_enum(:scan, PART).map { Regexp.last_match }
  private_class_method :parts
end

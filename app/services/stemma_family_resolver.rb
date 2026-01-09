# Service to resolve manuscript sigla to their highest-level family representation
# in the stemma codicum. Uses a greedy algorithm to find the minimal set of
# family sigla that cover a given set of manuscripts.
#
# Example:
#   resolver = StemmaFamilyResolver.new
#   resolver.resolve(["B", "N_A276_14"])
#   # => ["α"]  (both manuscripts belong to family α)
#
#   resolver.resolve(["B", "N_A276_14", "G", "S1328", "S1491", "S1661"])
#   # => ["α", "γ¹"]  (covers α + γ¹ families)
#
class StemmaFamilyResolver
  attr_reader :families, :hierarchy_order

  # @param hierarchy_file [String, nil] Path to stemma_hierarchy.json (defaults to stemmatology/output/)
  def initialize(hierarchy_file = nil)
    @hierarchy = load_hierarchy(hierarchy_file)
    @families = @hierarchy["families"] || {}
    @hierarchy_order = @hierarchy["hierarchy_order"] || []
  end

  # Given a set of manuscript sigla, return the minimal family representation
  # Uses a greedy algorithm: check families from largest to smallest,
  # and use a family if all its members are in the input set
  #
  # @param sigla [Array<String>] Manuscript sigla, e.g., ["B", "N_A276_14", "G"]
  # @return [Array<String>] Family sigla + remaining individual sigla
  def resolve(sigla)
    return [] if sigla.blank?

    # Normalize sigla (remove witness type markers like ², ᵐ, ⁱ and certainty markers)
    normalized = sigla.map { |s| normalize_siglum(s) }.uniq
    remaining = Set.new(normalized)
    result = []

    # Check families in hierarchy order (largest first)
    @hierarchy_order.each do |family|
      # Handle both array and single-string values (jsonlite auto_unbox)
      members = @families[family]
      members = [ members ] if members.is_a?(String)
      family_members = Set.new(members || [])

      # If all family members are in the remaining set, use this family
      if family_members.present? && family_members.subset?(remaining)
        result << family
        remaining -= family_members
      end

      break if remaining.empty?
    end

    # Sort families by size (descending), then add remaining individual sigla at the end
    sorted_families = result.sort_by { |f| -family_size(f) }

    # Individual sigla (singletons) come last, sorted alphabetically
    sorted_families + remaining.to_a.sort
  end

  # Get the number of members in a family
  def family_size(family)
    members = @families[family]
    return 0 if members.nil?
    members.is_a?(String) ? 1 : members.size
  end

  # Check if the resolver has valid hierarchy data
  def valid?
    @families.present? && @hierarchy_order.present?
  end

  private

  # Normalize a siglum by removing witness type markers and certainty indicators
  # "B²" -> "B", "Bᵐ" -> "B", "B?" -> "B"
  def normalize_siglum(siglum)
    siglum.to_s.gsub(/[²ᵐⁱ\?]/, "")
  end

  def load_hierarchy(file)
    path = file || default_hierarchy_path
    return {} unless File.exist?(path)

    JSON.parse(File.read(path))
  rescue JSON::ParserError => e
    Rails.logger.error("StemmaFamilyResolver: Failed to parse hierarchy JSON: #{e.message}")
    {}
  end

  def default_hierarchy_path
    Rails.root.join("stemmatology/output/stemma_hierarchy.json")
  end
end

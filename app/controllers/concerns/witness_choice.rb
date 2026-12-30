# The manuscript whose text a page shows instead of the edition: ?witness=B28
module WitnessChoice
  extend ActiveSupport::Concern

  included { helper_method :witness_choice }

  private

  def choose_witness(work)
    @witnesses = work.witnesses
    @witness = @witnesses.find { |manuscript| manuscript.siglum == params[:witness] }
  end

  # For links to pages that keep the choice
  def witness_choice = { witness: @witness&.siglum }
end

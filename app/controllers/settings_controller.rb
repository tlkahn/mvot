class SettingsController < ApplicationController
  def show
    @errors = {}
  end

  def update
    values = params.fetch(:settings, {}).permit(*LocalSettings::KEYS)
    @errors = LocalSettings.save(values, params.permit(remove: [])[:remove] || [])
    return render :show, status: :unprocessable_entity if @errors.any?

    redirect_to settings_path, notice: "Settings saved."
  end
end

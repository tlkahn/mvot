module Admin
  class VersionsController < ApplicationController
    before_action :require_admin!, except: [ :show ]
    before_action :require_login!, only: [ :show ]
    before_action :set_version, only: [ :show, :destroy ]

    def index
      @versions = Version.recent.includes(:user, :versionable)

      @versions = @versions.unreviewed if params[:unreviewed] == "true"
      @versions = @versions.for_type(params[:type]) if params[:type].present?
      @versions = @versions.since(params[:since].to_datetime) if params[:since].present?

      @versions = @versions.page(params[:page]).per(50) if @versions.respond_to?(:page)

      # Preload comment counts to avoid N+1 queries
      @comment_counts = VersionComment.where(version_id: @versions.map(&:id)).group(:version_id).count
    end

    def show
      # Auto-mark as reviewed when an admin views the version
      if admin? && !@version.reviewed?
        @version.mark_reviewed!(current_user)
      end
    end

    def destroy
      @version.destroy
      redirect_to admin_versions_path, notice: "Version deleted."
    end

    private

    def set_version
      @version = Version.find(params[:id])
    end
  end
end

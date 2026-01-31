module Admin
  class VersionsController < ApplicationController
    before_action :require_admin!, except: [ :show ]
    before_action :require_login!, only: [ :show ]
    before_action :set_version, only: [ :show, :mark_reviewed ]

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
    end

    def mark_reviewed
      @version.mark_reviewed!(current_user)
      redirect_to admin_versions_path(unreviewed: params[:unreviewed]),
                  notice: "Version marked as reviewed."
    end

    def mark_all_reviewed
      count = Version.unreviewed.update_all(
        reviewed: true,
        reviewed_at: Time.current,
        reviewed_by_id: current_user.id
      )

      redirect_to admin_versions_path, notice: "#{count} versions marked as reviewed."
    end

    private

    def set_version
      @version = Version.find(params[:id])
    end
  end
end

module Admin
  class VersionsController < ApplicationController
    before_action :set_version, only: [ :show, :destroy, :restore, :permanently_delete ]

    def index
      @versions = Version.kept.recent.includes(:user, :versionable)

      @versions = @versions.unreviewed if params[:unreviewed] == "true"
      @versions = @versions.for_type(params[:type]) if params[:type].present?
      @versions = @versions.since(params[:since].to_datetime) if params[:since].present?

      @versions = @versions.page(params[:page]).per(50) if @versions.respond_to?(:page)

      # Preload comment counts to avoid N+1 queries
      @comment_counts = VersionComment.where(version_id: @versions.map(&:id)).group(:version_id).count
    end

    def show
      @version.mark_reviewed! unless @version.reviewed?
    end

    def trash
      @versions = Version.discarded.recent.includes(:user, :versionable)
      @comment_counts = VersionComment.where(version_id: @versions.map(&:id)).group(:version_id).count
    end

    def destroy
      @version.discard
      redirect_to admin_versions_path, notice: "Version moved to trash."
    end

    def restore
      @version.restore
      redirect_to admin_versions_path, notice: "Version restored."
    end

    def permanently_delete
      @version.destroy
      redirect_to trash_admin_versions_path, notice: "Version permanently deleted."
    end

    private

    # A version belongs to its list: the trash for a discarded one. The trash belongs to the versions
    def back_fallback
      case action_name
      when "show"
        @version.discarded? ? [ "Trash", trash_admin_versions_path ] : [ "Versions", admin_versions_path(unreviewed: params[:unreviewed]) ]
      when "trash" then [ "Versions", admin_versions_path ]
      else super
      end
    end

    def set_version
      @version = Version.find(params[:id])
    end
  end
end

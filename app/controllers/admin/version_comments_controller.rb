module Admin
  class VersionCommentsController < ApplicationController
    before_action :require_login!
    before_action :set_version
    before_action :set_comment, only: [ :update, :destroy ]
    before_action :authorize_comment!, only: [ :update, :destroy ]

    def create
      @comment = @version.comments.build(comment_params)
      @comment.user = current_user

      if @comment.save
        redirect_to admin_version_path(@version), notice: "Comment added."
      else
        redirect_to admin_version_path(@version), alert: "Comment could not be saved."
      end
    end

    def update
      if @comment.update(comment_params)
        respond_to do |format|
          format.turbo_stream
          format.html { redirect_to admin_version_path(@version), notice: "Comment updated." }
        end
      else
        respond_to do |format|
          format.turbo_stream { render :update, status: :unprocessable_entity }
          format.html { redirect_to admin_version_path(@version), alert: "Comment could not be updated." }
        end
      end
    end

    def destroy
      @comment.destroy

      respond_to do |format|
        format.turbo_stream
        format.html { redirect_to admin_version_path(@version), notice: "Comment deleted." }
      end
    end

    private

    def set_version
      @version = Version.find(params[:version_id])
    end

    def set_comment
      @comment = @version.comments.find(params[:id])
    end

    def authorize_comment!
      unless @comment.user == current_user || admin?
        redirect_to admin_version_path(@version), alert: "You are not authorized to perform this action."
      end
    end

    def comment_params
      params.require(:version_comment).permit(:body)
    end
  end
end

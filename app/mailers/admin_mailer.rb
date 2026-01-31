class AdminMailer < ApplicationMailer
  def edit_notification(admin, version)
    @admin = admin
    @version = version
    @record_url = polymorphic_url(@version.versionable) if @version.versionable

    mail(
      to: admin.email,
      subject: "[MVOT] New edit: #{@version.versionable_type} #{@version.event}"
    )
  end

  def daily_digest(admin, versions)
    @admin = admin
    @versions = versions
    @grouped_versions = versions.group_by(&:versionable_type)

    mail(
      to: admin.email,
      subject: "[MVOT] Daily Edit Digest - #{versions.count} changes"
    )
  end

  def weekly_digest(admin, versions)
    @admin = admin
    @versions = versions
    @grouped_versions = versions.group_by(&:versionable_type)

    mail(
      to: admin.email,
      subject: "[MVOT] Weekly Edit Digest - #{versions.count} changes"
    )
  end
end

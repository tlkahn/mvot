# Log emails to console in development
if Rails.env.development?
  ActionMailer::Base.register_interceptor(Module.new do
    def self.delivering_email(mail)
      Rails.logger.info "=" * 80
      Rails.logger.info "EMAIL SENT"
      Rails.logger.info "=" * 80
      Rails.logger.info "To: #{mail.to.join(', ')}"
      Rails.logger.info "From: #{mail.from.join(', ')}"
      Rails.logger.info "Subject: #{mail.subject}"
      Rails.logger.info "-" * 80
      Rails.logger.info "Body:"
      Rails.logger.info mail.body.to_s
      Rails.logger.info "=" * 80
    end
  end)
end

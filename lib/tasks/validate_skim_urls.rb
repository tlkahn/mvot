#!/usr/bin/env ruby
# frozen_string_literal: true

# Script to validate skim_url generation for all readings with pdf_link data
# Usage: bin/rails runner lib/tasks/validate_skim_urls.rb

readings_with_pdf_links = Reading.where.not(pdf_link: [ nil, "", "{}" ])
total = readings_with_pdf_links.count
puts "Total readings with pdf_link: #{total}"
puts ""

errors = []
readings_with_pdf_links.find_each do |r|
  begin
    url = r.skim_url
    if url.nil?
      errors << "Reading #{r.id}: skim_url returned nil"
    elsif url == "url#page=page"
      errors << "Reading #{r.id}: skim_url still broken (url#page=page)"
    elsif !url.start_with?("skim://")
      errors << "Reading #{r.id}: skim_url doesn't start with skim:// (got: #{url})"
    end
  rescue => e
    errors << "Reading #{r.id}: Error - #{e.message}"
  end
end

if errors.empty?
  puts "✓ All #{total} readings with pdf_link have valid skim_url"
else
  puts "✗ Found #{errors.size} issues:"
  errors.each { |e| puts "  #{e}" }
  exit 1
end

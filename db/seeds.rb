# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

# Create sample users
puts "Creating sample users..."
admin = User.find_or_create_by!(email: "admin@example.com") do |user|
  user.password = "password123"
  user.password_confirmation = "password123"
  user.role = :admin
  user.email_verified = true
end
puts "Created admin user: #{admin.email}"

premium = User.find_or_create_by!(email: "premium@example.com") do |user|
  user.password = "password123"
  user.password_confirmation = "password123"
  user.role = :premium_user
  user.email_verified = true
end
puts "Created premium user: #{premium.email}"

verified_user = User.find_or_create_by!(email: "verified@example.com") do |user|
  user.password = "password123"
  user.password_confirmation = "password123"
  user.role = :verified
  user.email_verified = true
end
puts "Created verified user: #{verified_user.email}"

guest_user = User.find_or_create_by!(email: "guest@example.com") do |user|
  user.password = "password123"
  user.password_confirmation = "password123"
  user.role = :guest
  user.email_verified = false
end
puts "Created guest user: #{guest_user.email}"

# Create sample works with different visibility levels
puts "\nCreating sample works..."
Work.destroy_all
w = Work.create!(name: "Mālinīvijayottaratantra", slug: "mvot", visibility: :free)
puts "Created free work: #{w.name}"

# You can add more works with different visibility:
# premium_work = Work.create!(name: "Premium Work Example", slug: "premium", visibility: :premium)
# hidden_work = Work.create!(name: "Hidden Work Example", slug: "hidden", visibility: :hidden)

line = w.lines.create!(
  raw_line: "जगदर्णवमग्नानां तारकं तारकान्तकम्।",
  translation_en: "Savior of those sunk in the ocean of the world, destroyer of Tāraka."
)

o1 = line.originals.create!(original: "जगदर्णवमग्नानां", seq: 1)
o1.items.create!([
  { seq: 1, form: "जगत्",  lemma: "जगत्", pos: "noun",       gram: "neuter noun",                     gloss: "world; universe; all that exists" },
  { seq: 2, form: "अर्णव", lemma: "अर्णव", pos: "noun",       gram: "masculine noun",                  gloss: "ocean; sea; vast expanse of water" },
  { seq: 3, form: "मग्नं", lemma: "मग्न",  pos: "participle", gram: "past passive participle of √maj", gloss: "immersed; sunken; plunged" },
  { seq: 4, form: "आनाम्", lemma: "आनाम्", pos: "suffix",     gram: "genitive plural ending",          gloss: "of (those who…)" }
])

o2 = line.originals.create!(original: "तारकं", seq: 2)
o2.items.create!(seq: 1, form: "तारकं", lemma: "तारक", pos: "noun", gram: "neuter noun; accusative singular", gloss: "savior; deliverer; one who enables crossing over")

o3 = line.originals.create!(original: "तारकान्तकम्", seq: 3)
o3.items.create!([
  { seq: 1, form: "তारक",  lemma: "तारक", pos: "noun",  gram: "masculine noun",                    gloss: "Tāraka (name of a demon); also means savior" },
  { seq: 2, form: "अन्तकम्", lemma: "अन्तक", pos: "noun", gram: "neuter noun; accusative singular", gloss: "destroyer; ender; killer" }
])

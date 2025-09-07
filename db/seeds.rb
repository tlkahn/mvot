# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Example:
#
#   ["Action", "Comedy", "Drama", "Horror"].each do |genre_name|
#     MovieGenre.find_or_create_by!(name: genre_name)
#   end

Line.destroy_all

line = Line.create!(
  work: "Mālinīvijayottaratantra",
  raw_line: "जगदर्णवमग्नानां तारकं तारकान्तकम्।",
  translation_en: "Savior of those sunk in the ocean of the world, destroyer of Tāraka."
)

o1 = line.originals.create!(original: "जगदर्णवमग्नानां", seq: 1)
o1.items.create!([
  {seq:1, form:"जगत्",  lemma:"जगत्", pos:"noun",       gram:"neuter noun",                      gloss:"world; universe; all that exists"},
  {seq:2, form:"अर्णव", lemma:"अर्णव", pos:"noun",       gram:"masculine noun",                   gloss:"ocean; sea; vast expanse of water"},
  {seq:3, form:"मग्नं", lemma:"मग्न",  pos:"participle", gram:"past passive participle of √maj",  gloss:"immersed; sunken; plunged"},
  {seq:4, form:"आनाम्", lemma:"आनाम्", pos:"suffix",     gram:"genitive plural ending",           gloss:"of (those who…)"}
])

o2 = line.originals.create!(original: "तारकं", seq: 2)
o2.items.create!(seq:1, form:"तारकं", lemma:"तारक", pos:"noun", gram:"neuter noun; accusative singular", gloss:"savior; deliverer; one who enables crossing over")

o3 = line.originals.create!(original: "तारकान्तकम्", seq: 3)
o3.items.create!([
  {seq:1, form:"तारक",   lemma:"तारक", pos:"noun", gram:"masculine noun",                    gloss:"Tāraka (name of a demon); also means savior"},
  {seq:2, form:"अन्तकम्", lemma:"अन्तक", pos:"noun", gram:"neuter noun; accusative singular", gloss:"destroyer; ender; killer"}
])

line2 = Line.create!(
  work: "Mālinīvijayottaratantra",
  raw_line: "ॐ नमः शिवाय",
  translation_en: "Om, salutation to Shiva."
)

oa = line2.originals.create!(original: "ॐ", seq: 1)
oa.items.create!(seq: 1, form: "ॐ", lemma: "ॐ", pos: "interjection", gram: "sacred syllable", gloss: "Om")

ob = line2.originals.create!(original: "नमः", seq: 2)
ob.items.create!(seq: 1, form: "नमः", lemma: "नमस्", pos: "indeclinable", gram: "indeclinable particle used with dative", gloss: "salutation; reverence; bowing")

oc = line2.originals.create!(original: "शिवाय", seq: 3)
oc.items.create!(seq: 1, form: "शिवाय", lemma: "शिव", pos: "noun", gram: "masculine noun; dative singular", gloss: "to Shiva; for Shiva")

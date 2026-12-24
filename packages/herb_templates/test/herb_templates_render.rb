# generated/pages.rb is `herb-templates -m Pages templates`, run in this directory.
require_relative "generated/pages"

Post = Struct.new(:title, :score, :tags)
posts = [
  Post.new("Tom & \"Jerry\"", 9, ["cat", "<mouse>"]),
  Post.new("O'Brien\n2", 3, []),
  Post.new("zażółć", 7, ["pl"]),
]

puts Pages.layout(title: "T <1>") { Pages.index(posts: posts) }
puts Pages.layout(title: "admin") { Pages.index(posts: posts, user: "admin") }
puts Pages.layout(title: nil) { Pages.index(posts: [], user: "<bob>\n\"'\\") }
puts Pages.tricky(n: 2)
puts Pages.tricky(n: 0, label: :"<l>")

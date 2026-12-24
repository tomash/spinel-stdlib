require_relative "templates"
Post = Struct.new(:title, :score, :tags)
posts = [
  Post.new("Tom & \"Jerry\"", 9, ["cat", "<mouse>"]),
  Post.new("O'Brien\n2", 3, []),
  Post.new("zażółć", 7, ["pl"]),
]
def page(posts, user) = Templates.layout(title: "T <1>") { Templates.index(posts: posts, user: user) }

if ARGV[0] == "bench"
  t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  n = 0
  100_000.times { n += page(posts, "bob").bytesize }
  warn "100k pages, #{n} bytes: #{(Process.clock_gettime(Process::CLOCK_MONOTONIC) - t).round(2)}s"
else
  puts page(posts, nil), page(posts, "admin"), page([], "<bob>")
end

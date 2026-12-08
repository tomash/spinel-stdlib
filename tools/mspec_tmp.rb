# mspec's tmp/touch/rm_r, for the examples that name them (libspec.sh adds
# this file only there): spinel's mspec_lite.rb has none, so a spec writing
# a temp file (Digest::MD5.file) was a NameError under CRuby too.
def tmp(name, uniquify = true)
  dir = "/tmp/rubyspec_lite_#{Process.pid}"
  Dir.mkdir(dir) unless File.directory?(dir)
  File.join(dir, name)
end

def touch(name, mode = "w")
  File.open(name, mode) { |f| yield f if block_given? }
end

def rm_r(*paths)
  paths.each do |path|
    File.delete(path) if File.file?(path)
    dir = File.dirname(path)
    Dir.rmdir(dir) if dir.start_with?("/tmp/rubyspec_lite_") && Dir.empty?(dir)
  end
end

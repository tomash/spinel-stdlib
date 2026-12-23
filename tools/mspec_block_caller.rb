# mspec's block_caller and TIME_TOLERANCE, for the examples that name them
# (libspec.sh adds this file only there). expand_shared.rb writes
# `-> { ... }.should block_caller` as `blocks_caller?(-> { ... }).should == true`.
TIME_TOLERANCE = 20.0

# whether the lambda blocks the thread that calls it
def blocks_caller?(blk)
  t = Thread.new { blk.call }
  blocked = false
  while t.alive?
    if t.status == "sleep"
      blocked = true
      t.kill
      t.join
      break
    end
    Thread.pass
  end
  blocked
end

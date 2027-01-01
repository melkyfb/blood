# Standard library

std/os/net.blood and std/rt/blocking.blood contain pthread references.
The host compiler may use system services. The test ELF receives
only the scalar function. The negative test uses std.os.args with std.sys.Env
to verify that the service does not cross the boundary.

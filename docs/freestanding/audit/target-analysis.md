# Profiles

compiler/codegen/target_profile.blood centralizes TargetSpec and TargetProfile.
compiler/drive_core/target.blood consumes the profiles. The
x86_64-unknown-none-elf target is missing. The prototype supplies that triple
to llc and Clang for assembly. BLOOD_CPU=generic avoids inheriting the local CPU model.
The initial IR still uses the Linux x86-64 layout.

The experimental upstream/simon/os-pr03-target-none branch (763d947fd)
introduces none-x64, but documents C and TLS dependencies and preserves
the red zone. Integrating that revision requires resolving conflicts in
TargetSpec, emission and the driver. It has not been incorporated.

# keras (frigate dep) -> grain 0.2.19: test_async_unlink_limit replaces a
# semaphore that the previous test's thread may still release, so it fails at
# random on loaded builders. Only the test is racy, and nixpkgs runs it too.
# Drop once nixpkgs skips it or upstream fixes the test.
{
  nixpkgs.overlays = [
    (_final: prev: {
      pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
        (_pyfinal: pyprev: {
          grain = pyprev.grain.overridePythonAttrs (old: {
            disabledTests = (old.disabledTests or [ ]) ++ [ "test_async_unlink_limit" ];
          });
        })
      ];
    })
  ];
}

# Guest limits and camera sessions

Guest imports stop at six stored references. Login is required for new collections. Existing guest references remain local. Login and logout start a new gallery. Successful Photos exports create local save markers. Missing markers trigger a warning before an explicit switch.

44 Flutter tests passed, including concurrent guest imports, slot reuse, save markers and gallery transitions using temporary files and mock preferences. Analyzer reported four unused camera members and informational findings. Physical Photos permissions and end-to-end login cancellation still need device checks.

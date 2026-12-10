# libxkbcommon splits each library into its own package at packaging time,
# but doesn't declare them, so RDEPENDS on "libxkbcommon-x11" can't be
# resolved. Declare the split packages so other recipes can depend on them.
PACKAGES_DYNAMIC += "^libxkbcommon-.*"

set -ex

# Get the system Python binary and site-packages location
PY_BIN=$(which python3)
PY_VERSION_MAJOR_MINOR=$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
SITE_PACKAGES="/usr/local/lib/python${PY_VERSION_MAJOR_MINOR}/site-packages"

# Ensure the site-packages directory exists
mkdir -p "${SITE_PACKAGES}"

# Ensure Python can find packages in the target directory
# /usr/local/lib/python*/site-packages should be in sys.path, but verify
python3 << PYTHON_SCRIPT
import sys
import site
import os

site_packages = "${SITE_PACKAGES}"

# Ensure it's in sys.path
if site_packages not in sys.path:
    sys.path.insert(0, site_packages)
    if os.path.exists(site_packages):
        site.addsitedir(site_packages)
PYTHON_SCRIPT

# Install numpy system-wide
uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" --force-reinstall ${NUMPY_PACKAGE}

# Verify numpy can be imported (this ensures Python can find it)
python3 << PYTHON_SCRIPT
import sys
import site
import os

# Ensure site-packages is in path before importing
site_packages = "${SITE_PACKAGES}"
if site_packages not in sys.path:
    sys.path.insert(0, site_packages)
    if os.path.exists(site_packages):
        site.addsitedir(site_packages)

# Now try to import numpy
try:
    import numpy
    print(f"✓ numpy imported successfully: {numpy.__version__}")
except ImportError as e:
    print(f"✗ ERROR: Failed to import numpy: {e}")
    print(f"Python sys.path:")
    for p in sys.path:
        print(f"  {p}")
    print(f"\nChecking if numpy exists in {site_packages}:")
    numpy_path = os.path.join(site_packages, "numpy")
    if os.path.exists(numpy_path):
        print(f"  ✓ numpy directory exists: {numpy_path}")
    else:
        print(f"  ✗ numpy directory NOT found: {numpy_path}")
    sys.exit(1)
PYTHON_SCRIPT

set +e

# some libraries are more tightly-coupled with numpy and might not like minor version changes.
# for example, numba 0.61 requires numpy<2.2.
uv pip show numba

if [ $? = 0 ]; then
  python3 -c 'import numba'
  if [ $? != 0 ]; then # numba failed to import (presumably due to numpy being changed)
    uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" --force-reinstall numba
  fi
fi

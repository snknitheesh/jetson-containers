#!/usr/bin/env bash
set -ex
echo "Building torchvision ${TORCHVISION_VERSION}"

# Get the system Python binary and site-packages location
PY_BIN=$(which python3)
PY_VERSION_MAJOR_MINOR=$(python3 -c 'import sys; print(f"{sys.version_info.major}.{sys.version_info.minor}")')
SITE_PACKAGES="/usr/local/lib/python${PY_VERSION_MAJOR_MINOR}/site-packages"

# Ensure Python can find packages in the target directory by adding to PYTHONPATH
export PYTHONPATH="${SITE_PACKAGES}:${PYTHONPATH:-}"

# Ensure setuptools is available (provides distutils for Python 3.12+)
# For Python 3.12+, distutils was removed and setuptools provides it
# We need to install setuptools to Python's actual site-packages, not a target directory
# Get the actual site-packages directory from Python
ACTUAL_SITE_PACKAGES=$(python3 -c "import site; print(site.getsitepackages()[0] if site.getsitepackages() else '')" 2>/dev/null || echo "")

if ! python3 -c "import distutils" 2>/dev/null; then
    echo "Installing setuptools to provide distutils..."
    # Try installing to Python's actual site-packages
    if [ -n "${ACTUAL_SITE_PACKAGES}" ] && [ -d "${ACTUAL_SITE_PACKAGES}" ]; then
        uv pip install --python "${PY_BIN}" --target "${ACTUAL_SITE_PACKAGES}" setuptools || \
        python3 -m pip install --break-system-packages setuptools
    else
        # Fallback: try installing with pip to system location
        python3 -m pip install --break-system-packages setuptools || \
        uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" setuptools
    fi
    # Force Python to reload site-packages
    python3 -c "import site; site.main()" 2>/dev/null || true
fi

# Verify setuptools is installed (distutils will be available after importing setuptools)
python3 -c "import setuptools; print('setuptools available')" || {
    echo "ERROR: setuptools not available"
    exit 1
}

BRANCH_VERSION=$(echo "$TORCHVISION_VERSION" | sed 's/^\([0-9]*\.[0-9]*\)\.0$/\1/')
git clone --branch=v${TORCHVISION_VERSION} --recursive --depth=1 https://github.com/pytorch/vision /opt/torchvision ||
git clone --branch=release/${BRANCH_VERSION} --recursive --depth=1 https://github.com/pytorch/vision /opt/torchvision ||
git clone --recursive --depth=1 https://github.com/pytorch/vision /opt/torchvision
cd /opt/torchvision

# For Python 3.12+, we need to import setuptools before distutils is available
# Patch setup.py to import setuptools at the very beginning
if ! python3 -c "import distutils" 2>/dev/null; then
    # Add setuptools import at the top of setup.py if it's not already there
    if ! grep -q "^import setuptools" setup.py 2>/dev/null; then
        sed -i '1i import setuptools  # Required for Python 3.12+ to provide distutils' setup.py
    fi
fi

BUILD_VERSION=${TORCHVISION_VERSION} \
python3 setup.py --verbose bdist_wheel --dist-dir /opt

cd ../
rm -rf /opt/torchvision

uv pip install --python "${PY_BIN}" --target "${SITE_PACKAGES}" /opt/torchvision*.whl
python3 -c 'import torchvision; print(torchvision.__version__);'

twine upload --verbose /opt/torchvision*.whl || echo "failed to upload wheel to ${TWINE_REPOSITORY_URL}"

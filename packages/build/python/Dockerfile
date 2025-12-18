#---
# name: python
# group: build
# depends: [build-essential, pip_cache]
# notes: installs core `python3` packages and `pip`
#---
ARG BASE_IMAGE
FROM ${BASE_IMAGE}

ARG PYTHON_VERSION \
    PYTHON_FREE_THREADING=0 \
    TMP=/tmp/python

ENV PYTHON_VERSION=${PYTHON_VERSION} \
    PYTHON_FREE_THREADING=${PYTHON_FREE_THREADING} \
    PYTHONFAULTHANDLER=1 \
    PYTHONUNBUFFERED=1 \
    PYTHONIOENCODING=utf-8 \
    PYTHONHASHSEED=random \
    PIP_NO_CACHE_DIR=true \
    PIP_CACHE_PURGE=true \
    PIP_ROOT_USER_ACTION=ignore \
    PIP_DISABLE_PIP_VERSION_CHECK=on \
    PIP_DEFAULT_TIMEOUT=100 \
    PIP_WHEEL_DIR=/opt/wheels \
    PIP_VERBOSE=1 \
    TWINE_NON_INTERACTIVE=1 \
    DEBIAN_FRONTEND=noninteractive \
    PATH=/usr/bin:/usr/local/bin:$PATH

# PYTHONPATH will be set by install.sh to include /usr/local/lib/python3.12/site-packages
# This ensures packages installed with --target are always found

#PYTHONPATH=/opt/venv/lib/python${PYTHON_VERSION_ARG}/site-packages:/usr/lib/python3/dist-packages:$PYTHONPATH \

COPY install.sh $TMP/
RUN $TMP/install.sh

# Set PYTHONPATH as environment variable so it's available in all contexts
# Calculate the site-packages path and set it in both profile.d and as a wrapper
RUN PYTHON_VERSION=$(python3 -c "import sys; print(f'{sys.version_info.major}.{sys.version_info.minor}')") && \
    SITE_PACKAGES="/usr/local/lib/python${PYTHON_VERSION}/site-packages" && \
    echo "export PYTHONPATH=\"${SITE_PACKAGES}:\${PYTHONPATH:-}\"" >> /etc/profile.d/python-site-packages.sh && \
    chmod 644 /etc/profile.d/python-site-packages.sh && \
    # Also create a wrapper script that ensures PYTHONPATH is set
    echo '#!/bin/bash' > /usr/local/bin/python3-wrapper && \
    echo "export PYTHONPATH=\"${SITE_PACKAGES}:\${PYTHONPATH:-}\"" >> /usr/local/bin/python3-wrapper && \
    echo 'exec /usr/bin/python3 "$@"' >> /usr/local/bin/python3-wrapper && \
    chmod +x /usr/local/bin/python3-wrapper

# Set PYTHON_GIL=0 for free-threaded builds
RUN if [ "${PYTHON_FREE_THREADING}" = "1" ]; then \
      echo "export PYTHON_GIL=0" >> /etc/bash.bashrc; \
    fi

#!/usr/bin/env bash
set -e

DOCKER_ENV_DIR=$(dirname $(readlink -f $0 ))
VERSION=v$(cat ${DOCKER_ENV_DIR}/version)
IMAGE_REPO=ghcr.io/fruch/hydra  # DEMO: was scylladb/hydra

SCT_DIR=$(dirname $(dirname ${DOCKER_ENV_DIR}))
PY_PREREQS_FILE=requirements.txt

if [[ -n "$(docker images ${IMAGE_REPO}:${VERSION} -q)" ]]; then
    echo "Local image exists. Not building."
else
    echo "Hydra image with version $VERSION not found locally. Building..."
    cd "${DOCKER_ENV_DIR}"
    REQUIREMENTS_IN=$(realpath --relative-to=${DOCKER_ENV_DIR} ${SCT_DIR}/requirements.in)
    # resolve for the image's Python, not the Python of whatever machine runs this script
    PYTHON_VERSION=$(sed -n 's/^ARG PYTHON_IMAGE_TAG=\([0-9]*\.[0-9]*\).*/\1/p' Dockerfile)
    uv pip compile $REQUIREMENTS_IN --python-version ${PYTHON_VERSION} --generate-hashes > ${SCT_DIR}/${PY_PREREQS_FILE}
    sed 's|\.\./\.\./requirements.in|requirements.in|' -i  ${SCT_DIR}/requirements.txt
    cp -f ${SCT_DIR}/${PY_PREREQS_FILE} .
    docker build --network=host -t ${IMAGE_REPO}:${VERSION} .
    rm -f ${PY_PREREQS_FILE}
    cd -
fi

# SCT-1570 B3: the PR build runs with no secret and stops here; hydra-image-publish.yaml pushes.
if [[ -n "${HYDRA_NO_PUSH}" ]]; then
    echo "HYDRA_NO_PUSH is set: built ${IMAGE_REPO}:${VERSION}, not pushing."
    exit 0
fi
docker login
echo "Tagging and pushing..."
docker push ${IMAGE_REPO}:${VERSION}
echo "Done."

#!/bin/bash
# =====================================================================
# Build & push de la imagen de la Function rotadora a OCIR.
#
# Correr UNA VEZ antes del primer terraform apply.
# =====================================================================
set -e

PROJECT_NAME="${PROJECT_NAME:-vault-lab}"
FUNCTION_NAME="${FUNCTION_NAME:-secret-rotator}"
TAG="${TAG:-1.0.0}"
REGION_KEY="${REGION_KEY:-iad}"

if [ -z "$NAMESPACE" ]; then
    echo "Detectando namespace de Object Storage..."
    NAMESPACE=$(oci os ns get --query 'data' --raw-output)
fi

if [ -z "$NAMESPACE" ]; then
    echo "ERROR: no pude detectar el namespace. Ejecuta 'oci os ns get' manualmente."
    exit 1
fi

IMAGE_TAG="${REGION_KEY}.ocir.io/${NAMESPACE}/${PROJECT_NAME}/${FUNCTION_NAME}:${TAG}"

echo ""
echo "============================================================"
echo "Configuracion:"
echo "  Region key:   $REGION_KEY"
echo "  Namespace:    $NAMESPACE"
echo "  Project:      $PROJECT_NAME"
echo "  Function:     $FUNCTION_NAME"
echo "  Tag:          $TAG"
echo "  Image URL:    $IMAGE_TAG"
echo "============================================================"
echo ""

echo "Login a OCIR..."
echo "Username format: <namespace>/<oci-username>"
echo "  Ejemplo: ${NAMESPACE}/tuemail@dominio.com"
echo "Password: tu Auth Token (NO tu password de consola)"
echo ""

docker login "${REGION_KEY}.ocir.io"

echo ""
echo "Construyendo imagen (linux/amd64)..."
cd "$(dirname "$0")/function-code"
docker build --platform linux/amd64 -t "$IMAGE_TAG" .

echo ""
echo "Push a OCIR..."
docker push "$IMAGE_TAG"

echo ""
echo "============================================================"
echo "DONE. Actualiza terraform.tfvars con:"
echo ""
echo "  rotation_function_image_url = \"${IMAGE_TAG}\""
echo ""
echo "Luego: terraform apply"
echo "============================================================"

"""
OCI Function: secret-rotator
============================
Rota secrets del Vault publicando una nueva version con contenido random.

Cuando Vault dispara la rotacion (segun el rotation_config del secret),
manda un payload con:
  - secret_id: OCID del secret a rotar
  - stage: "PENDING" o "CURRENT"

La Function:
  1. Lee la metadata del secret (para saber tipo/length)
  2. Genera un nuevo valor random segun el tipo
  3. Publica una nueva version del secret
  4. Retorna 200 OK

Autenticacion: Resource Principal (sin API keys).
"""
import io
import json
import base64
import logging
import os
import secrets
import string
import traceback

import oci
from fdk import response

logging.getLogger().setLevel(logging.INFO)


def generate_password(length=32):
    """Genera un password de N caracteres con letras, numeros y especiales."""
    alphabet = string.ascii_letters + string.digits + "!@#$%^&*()_+-="
    return "".join(secrets.choice(alphabet) for _ in range(length))


def generate_api_token(length=48):
    """Genera un token hexadecimal de N caracteres."""
    return "".join(secrets.choice(string.hexdigits.lower()[:16]) for _ in range(length))


def generate_secret_value(secret_type, length):
    """Genera un valor segun el tipo declarado en la metadata del secret."""
    length = int(length) if length else 32

    if secret_type == "password":
        return generate_password(length)
    elif secret_type == "api_token":
        return generate_api_token(length)
    else:
        # Default: password
        return generate_password(length)


def rotate_secret(secret_client, secret_id):
    """
    Rota un secret:
      1. Lee la metadata del secret original
      2. Genera un nuevo valor segun la metadata
      3. Publica una nueva version usando update_secret

    Retorna dict con el resultado.
    """
    logging.info(f"Rotando secret {secret_id}...")

    # Obtener el secret para leer metadata
    secret = secret_client.get_secret(secret_id=secret_id).data
    metadata = secret.metadata or {}
    secret_type = metadata.get("secret_type", "password")
    length = metadata.get("length", "32")

    logging.info(f"Tipo: {secret_type}, length: {length}")

    # Generar nuevo valor
    new_value = generate_secret_value(secret_type, length)
    new_value_b64 = base64.b64encode(new_value.encode("utf-8")).decode("utf-8")

    # Publicar nueva version
    update_details = oci.vault.models.UpdateSecretDetails(
        secret_content=oci.vault.models.Base64SecretContentDetails(
            content_type="BASE64",
            content=new_value_b64,
            stage="CURRENT",
        )
    )

    result = secret_client.update_secret(
        secret_id=secret_id,
        update_secret_details=update_details,
    )

    logging.info(f"Nueva version publicada: {result.data.current_version_number}")

    return {
        "secret_id": secret_id,
        "secret_name": secret.secret_name,
        "new_version": result.data.current_version_number,
        "secret_type": secret_type,
        "value_length": length,
    }


def handler(ctx, data: io.BytesIO = None):
    """Entry point de la Function."""
    try:
        # Cuando Vault dispara la rotacion, el payload viene en 'data'
        # con formato: {"secretId": "ocid1...", "stage": "PENDING", ...}
        #
        # Cuando la invocacion es manual (testing), el payload puede ser:
        #   {"secret_id": "ocid1..."} o vacio para rotar todos.
        body = {}
        if data:
            try:
                body = json.loads(data.getvalue())
            except (ValueError, AttributeError):
                body = {}

        # Vault manda 'secretId' (camelCase), invocacion manual puede
        # mandar 'secret_id' (snake_case). Aceptamos ambos.
        secret_id = body.get("secretId") or body.get("secret_id")

        if not secret_id:
            return response.Response(
                ctx,
                response_data=json.dumps({
                    "error": "Falta 'secretId' en el payload",
                    "usage": "Invocacion manual: --body '{\"secret_id\": \"ocid1...\"}'",
                }),
                headers={"Content-Type": "application/json"},
                status_code=400,
            )

        # Autenticar con Resource Principal
        signer = oci.auth.signers.get_resource_principals_signer()
        secret_client = oci.vault.VaultsClient(config={}, signer=signer)

        # Rotar
        result = rotate_secret(secret_client, secret_id)

        return response.Response(
            ctx,
            response_data=json.dumps({
                "status": "success",
                **result,
            }),
            headers={"Content-Type": "application/json"},
            status_code=200,
        )

    except Exception as e:
        logging.exception("Error rotando secret")
        error_body = {
            "status": "error",
            "error_type": type(e).__name__,
            "error_message": str(e),
            "traceback": traceback.format_exc(),
        }
        return response.Response(
            ctx,
            response_data=json.dumps(error_body),
            headers={"Content-Type": "application/json"},
            status_code=500,
        )

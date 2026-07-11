# =====================================================================
# Dockerfile para OCI Functions Python 3.11
#
# LECCION APRENDIDA: el ENTRYPOINT correcto NO es `/python/bin/fdk` ni
# `python /python/fdk/scripts/fdk.py` (circular import).
#
# La forma que SI funciona: importar el modulo y llamar main().
# =====================================================================
FROM fnproject/python:3.11-dev as build-stage

WORKDIR /function
ADD requirements.txt /function/
RUN pip3 install --target /python/ --no-cache-dir --upgrade pip \
    && pip3 install --target /python/ --no-cache-dir -r requirements.txt \
    && rm -fr ~/.cache/pip /tmp/* requirements.txt

ADD . /function/

FROM fnproject/python:3.11
WORKDIR /function
COPY --from=build-stage /function /function
COPY --from=build-stage /python /python

ENV PYTHONPATH=/function:/python
ENTRYPOINT ["python3.11", "-c", "from fdk.scripts.fdk import main; main()", "/function/func.py", "handler"]

from firebase_functions import https_fn
from firebase_functions.options import set_global_options

set_global_options(max_instances=3)


@https_fn.on_request()
def salud(req: https_fn.Request) -> https_fn.Response:
    return https_fn.Response(
        '{"estado": "ok"}',
        status=200,
        mimetype="application/json",
    )
class ClassifierError(Exception):
    """A failure the app can act on. Carries a code, never provider text or the request."""

    def __init__(self, code: str) -> None:
        super().__init__(code)
        self.code = code

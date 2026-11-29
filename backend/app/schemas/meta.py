from pydantic import BaseModel, ConfigDict


class LanguageOut(BaseModel):
    code: str
    native_name: str
    english_name: str


class CityOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    state: str
    country: str


class AppConfigOut(BaseModel):
    languages: list[LanguageOut]
    default_language: str
    waste_streams: list[str]
    guest_features: list[str]
    ai_mode: str  # "mock" means responses are sample data, not real AI

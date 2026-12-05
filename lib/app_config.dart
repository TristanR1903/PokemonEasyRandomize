const settingsString =
    '322GAgEAQL8AP8AAgEEAAIeJAAEFAAAFAABAQABAgAAAAAAAAAAMgEyAQAICTIGBAAyAAEAC0VtZXJhbGQgKEcpg4SMkuPDOIo=';
const romBaseName = 'PokemonEasyRandomize';
const appVersion = String.fromEnvironment(
  'APP_VERSION',
  defaultValue: '1.0.0',
);
const updateRepository = String.fromEnvironment(
  'UPDATE_REPOSITORY',
  defaultValue: 'TristanR1903/PokemonEasyRandomize',
);

String localized(String language, String german, String english) =>
    language == 'en' ? english : german;

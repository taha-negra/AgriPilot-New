module.exports = {
  preset: "ts-jest",
  testEnvironment: "node",
  rootDir: ".",
  roots: ["<rootDir>/test"],
  testMatch: ["**/*.e2e-spec.ts"],
  moduleFileExtensions: ["ts", "js", "json"],
  testTimeout: 30000,
  // @nestjs/schedule garde des handles ouverts apres app.close() en e2e ;
  // forceExit evite que Jest reste bloque a la fin sans rien indiquer.
  forceExit: true,
};

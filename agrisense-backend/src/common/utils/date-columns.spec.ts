import { types } from "pg";
import { readDateColumnsAsText } from "./date-columns";

describe("readDateColumnsAsText", () => {
  beforeAll(() => readDateColumnsAsText());

  it("garde le jour exact d'une colonne DATE, quel que soit le fuseau", () => {
    const parse = types.getTypeParser(types.builtins.DATE);

    expect(parse("2026-12-25")).toBe("2026-12-25");
    expect(JSON.stringify({ date_vente: parse("2026-01-01") })).toBe(
      '{"date_vente":"2026-01-01"}',
    );
  });

  it("laisse les horodatages en objets Date", () => {
    const parse = types.getTypeParser(types.builtins.TIMESTAMPTZ);
    const value = parse("2026-12-25 10:30:00+00") as unknown as Date;

    expect(value).toBeInstanceOf(Date);
    expect(value.toISOString()).toBe("2026-12-25T10:30:00.000Z");
  });
});

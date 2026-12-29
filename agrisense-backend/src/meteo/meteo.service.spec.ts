import { MeteoService } from "./meteo.service";

const ONE_HOUR_MS = 60 * 60 * 1000;

function serviceWithLatest(row: Record<string, any> | null) {
  const query = jest.fn().mockResolvedValue(row ? [row] : []);
  const service = new MeteoService({ query } as any);
  const importForExploitation = jest
    .spyOn(service, "importForExploitation")
    .mockResolvedValue({ meteo: { id_meteo: 2 } } as any);
  return { service, query, importForExploitation };
}

describe("MeteoService - derniere meteo", () => {
  it("garde une meteo recente, meme si la base et le serveur n'ont pas le meme fuseau", async () => {
    // Base en UTC, serveur en UTC+1 : une ligne toute neuve semble vieille d'une heure.
    const { service, importForExploitation } = serviceWithLatest({
      id_meteo: 1,
      created_at: new Date(Date.now() - ONE_HOUR_MS),
      est_perimee: false,
    });

    const latest = await service.latest(57);

    expect(importForExploitation).not.toHaveBeenCalled();
    expect(latest.id_meteo).toBe(1);
    expect(latest).not.toHaveProperty("est_perimee");
  });

  it("calcule l'age avec l'horloge de la base", async () => {
    const { service, query } = serviceWithLatest({
      id_meteo: 1,
      est_perimee: false,
    });

    await service.latest(57);

    expect(query.mock.calls[0][0]).toContain(
      "created_at < LOCALTIMESTAMP - INTERVAL '55 minutes'",
    );
  });

  it("actualise une meteo perimee", async () => {
    const { service, importForExploitation } = serviceWithLatest({
      id_meteo: 1,
      created_at: new Date(),
      est_perimee: true,
    });

    const latest = await service.latest(57);

    expect(importForExploitation).toHaveBeenCalledWith(57);
    expect(latest.id_meteo).toBe(2);
  });

  it("importe la meteo quand il n'y en a pas encore", async () => {
    const { service, importForExploitation } = serviceWithLatest(null);

    const latest = await service.latest(57);

    expect(importForExploitation).toHaveBeenCalledWith(57);
    expect(latest.id_meteo).toBe(2);
  });

  it("rend l'ancienne meteo si l'actualisation echoue", async () => {
    const { service, importForExploitation } = serviceWithLatest({
      id_meteo: 1,
      est_perimee: true,
    });
    importForExploitation.mockRejectedValue(new Error("hors ligne"));
    jest.spyOn((service as any).logger, "warn").mockImplementation();

    const latest = await service.latest(57);

    expect(latest).toEqual({ id_meteo: 1 });
  });
});

describe("MeteoService - previsions horaires", () => {
  async function saveForecasts(hourly: Record<string, any>) {
    const query = jest.fn().mockResolvedValue([]);
    const service = new MeteoService({ query } as any) as any;
    await service.saveHourlyForecasts(57, 33.89, -5.55, { hourly });
    return query;
  }

  it("enregistre toutes les heures en une seule requete", async () => {
    const time = Array.from(
      { length: 168 },
      (_, hour) =>
        `2026-12-${25 + Math.floor(hour / 24)}T${`${hour % 24}`.padStart(2, "0")}:00`,
    );

    const query = await saveForecasts({
      time,
      temperature_2m: time.map((_, hour) => hour / 10),
      weather_code: time.map(() => 3),
    });

    expect(query).toHaveBeenCalledTimes(1);
    const [, params] = query.mock.calls[0];
    expect(params.slice(0, 3)).toEqual([57, 33.89, -5.55]);
    const rows = JSON.parse(params[3]);
    expect(rows).toHaveLength(168);
    expect(rows[12]).toMatchObject({
      time: "2026-12-25T12:00",
      temperature_2m: 1.2,
      weather_code: 3,
      rain: null,
    });
  });

  it("garde la derniere valeur quand une heure est presente deux fois", async () => {
    const query = await saveForecasts({
      time: ["2027-03-07T02:00", "2027-03-07T02:00"],
      temperature_2m: [10, 11],
    });

    const rows = JSON.parse(query.mock.calls[0][1][3]);
    expect(rows).toHaveLength(1);
    expect(rows[0].temperature_2m).toBe(11);
  });

  it("n'envoie rien sans prevision", async () => {
    expect(await saveForecasts({})).not.toHaveBeenCalled();
  });

  it("cherche les alertes a partir de l'heure locale, pas de celle de la base", async () => {
    const query = jest.fn().mockResolvedValue([]);
    const service = new MeteoService({ query } as any) as any;

    await service.buildAgronomicWeatherAlerts(57);

    const [sql, params] = query.mock.calls.find(([text]) =>
      text.includes("FROM meteo_prevision"),
    );
    expect(sql).not.toContain("NOW()");
    expect(params[1]).toBeInstanceOf(Date);
  });
});

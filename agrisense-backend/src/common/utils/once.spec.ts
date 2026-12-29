import { readOnce, runOnce } from "./once";

describe("runOnce", () => {
  it("ne lance la preparation qu'une fois, meme pour des appels simultanes", async () => {
    const task = jest.fn().mockResolvedValue("pret");
    const prepare = runOnce(task);

    await Promise.all([prepare(), prepare()]);
    await prepare();

    expect(task).toHaveBeenCalledTimes(1);
  });

  it("recommence apres un echec", async () => {
    const task = jest
      .fn()
      .mockRejectedValueOnce(new Error("base endormie"))
      .mockResolvedValue(undefined);
    const prepare = runOnce(task);

    await expect(prepare()).rejects.toThrow("base endormie");
    await expect(prepare()).resolves.toBeUndefined();

    expect(task).toHaveBeenCalledTimes(2);
  });
});

describe("readOnce", () => {
  it("partage une lecture entre les etapes d'un meme calcul", async () => {
    const read = jest.fn().mockResolvedValue([1, 2]);
    const shared = new Map();

    const [first, second] = await Promise.all([
      readOnce(shared, "salaries", read),
      readOnce(shared, "salaries", read),
    ]);

    expect(first).toBe(second);
    expect(read).toHaveBeenCalledTimes(1);
  });

  it("relit pour un autre calcul", async () => {
    const read = jest.fn().mockResolvedValue([]);
    await readOnce(new Map(), "salaries", read);
    await readOnce(new Map(), "salaries", read);
    expect(read).toHaveBeenCalledTimes(2);
  });
});

// One shelf of a small library
type Props = { topic: string; books: number };

export function Shelf({ topic, books }: Props) {
  const label = `${topic}: ${books}`;
  return (
    <section className="shelf" tabIndex={0}>
      <Title text={label} />
    </section>
  );
}

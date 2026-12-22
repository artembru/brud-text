// Loans in a small library
export interface Loan {
  title: string;
  days: number;
}

const MAX_DAYS = 21;

export function isLate(loan: Loan, grace = 0): boolean {
  return loan.days > MAX_DAYS + grace;
}

console.log(isLate({ title: "Maps", days: 30 }), `limit ${MAX_DAYS}`);

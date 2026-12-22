// A tiny shopping list
const TAX_RATE = 0.2;

class ShoppingList {
  constructor(name) {
    this.name = name;
    this.items = [];
  }

  add(title, price, count = 1) {
    if (price < 0) {
      throw new Error("The price can't be negative");
    }
    this.items.push({ title, price, count });
    return this;
  }

  /* Total with tax, rounded to two decimals */
  total() {
    const net = this.items.reduce((sum, item) => sum + item.price * item.count, 0);
    return Math.round(net * (1 + TAX_RATE) * 100) / 100;
  }
}

const list = new ShoppingList("Picnic")
  .add("Bread", 2.4)
  .add("Apples", 0.5, 6);

for (const { title, count } of list.items) {
  console.log(`${count} x ${title}`);
}
console.log(`Total: ${list.total()}`);

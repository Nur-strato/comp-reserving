const search = document.querySelector('#search');
const book = document.querySelector('#book');
const computersBox = document.querySelector('#computers');
const message = document.querySelector('#message');
const summary = document.querySelector('#summary');
let selection = null; // { computerId, from, to }

async function api(url, body) {
  const res = await fetch(url, body && {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  if (res.status === 204) return null;
  const data = await res.json();
  if (!res.ok) throw new Error(data.error);
  return data;
}

// textContent keeps user input from being treated as HTML
function element(tag, text = '', className = '') {
  const node = document.createElement(tag);
  node.textContent = text;
  node.className = className;
  return node;
}

function formatTime(from, to) {
  const day = { day: 'numeric', month: 'short' };
  const time = { hour: '2-digit', minute: '2-digit', hour12: false };
  return `${new Date(from).toLocaleString('en-GB', { ...day, ...time })} – ${
    new Date(to).toLocaleTimeString('en-GB', time)}`;
}

// pc is null when nothing is selected
function select(pc, from, to) {
  selection = pc && { computerId: pc.id, from, to };
  book.querySelector('button').disabled = !pc;
  if (!pc) {
    summary.textContent = 'Choose a free computer to see the price.';
    return;
  }
  const hours = (new Date(to) - new Date(from)) / 3600_000;
  summary.replaceChildren(
    element('strong', `${pc.zone}, computer ${pc.number}`),
    formatTime(from, to),
    element('strong', `${pc.price_per_hour * hours} som`, 'price'),
  );
}

let messageTimer;
function show(text, isError = false) {
  clearTimeout(messageTimer);
  message.textContent = text;
  message.classList.toggle('error', isError);
  messageTimer = setTimeout(() => { message.textContent = ''; }, 6000);
}

async function run(action) {
  try {
    await action();
  } catch (error) {
    show(error.message, true);
  }
}

async function loadComputers() {
  select(null);
  const start = new Date(search.start.value);
  const from = start.toISOString();
  const to = new Date(start.getTime() + search.hours.value * 3600_000).toISOString();
  const computers = await api(
    `/api/clubs/${search.club.value}/computers?${new URLSearchParams({ from, to })}`,
  );
  computersBox.replaceChildren();
  let zone;
  let grid;
  for (const pc of computers) {
    if (pc.zone !== zone) {
      zone = pc.zone;
      const box = element('div', '', 'zone');
      const title = element('h3', zone);
      title.append(element('span', `${Number(pc.price_per_hour)} som per hour`));
      grid = element('div', '', 'pcs');
      box.append(title, grid);
      computersBox.append(box);
    }
    const button = element('button', pc.number, 'pc');
    button.disabled = !pc.is_free;
    button.ariaLabel = `${zone}, computer ${pc.number}, ${pc.is_free ? 'free' : 'busy'}`;
    button.ariaPressed = 'false';
    button.onclick = () => {
      computersBox.querySelectorAll('.pc').forEach((b) => { b.ariaPressed = String(b === button); });
      select(pc, from, to);
    };
    grid.append(button);
  }
}

async function loadBookings() {
  const rows = (await api('/api/bookings')).map((b) => {
    const row = element('tr');
    const status = b.status === 'cancelled' ? 'cancelled' : b.is_paid ? 'paid' : 'not paid';
    const computer = element('td', `${b.zone} ${b.computer}`);
    computer.append(element('small', b.club));
    const customer = element('td', b.customer);
    customer.append(element('small', b.phone));
    const statusCell = element('td');
    statusCell.append(element('span', status, `status ${status.replace(' ', '-')}`));
    row.append(element('td', b.id), computer, customer, element('td', formatTime(b.starts_at, b.ends_at)),
      element('td', `${Number(b.total_price)} som`), statusCell);
    const actions = element('td');
    if (status === 'not paid') {
      for (const [label, path] of [['Pay', 'pay'], ['Cancel', 'cancel']]) {
        const button = element('button', label);
        button.onclick = () => run(async () => {
          await api(`/api/bookings/${b.id}/${path}`, {});
          await Promise.all([loadBookings(), loadComputers()]);
        });
        actions.append(button);
      }
    }
    row.append(actions);
    return row;
  });
  document.querySelector('#bookings').replaceChildren(...rows);
}

search.onsubmit = (event) => {
  event.preventDefault();
  run(loadComputers);
};

// Changing the search makes the shown computers outdated
search.oninput = () => {
  select(null);
  computersBox.replaceChildren();
};

book.onsubmit = (event) => {
  event.preventDefault();
  run(async () => {
    const booking = await api('/api/bookings', {
      ...selection,
      fullName: book.fullName.value,
      phone: book.phone.value,
    });
    book.reset();
    await Promise.all([loadBookings(), loadComputers()]);
    show(`Booking #${booking.id} created: ${Number(booking.total_price)} som`);
  });
};

run(async () => {
  const clubs = await api('/api/clubs');
  search.club.append(...clubs.map((c) => new Option(`${c.name}, ${c.address}`, c.id)));
  // Default: the next full hour, in local time
  const next = new Date();
  next.setHours(next.getHours() + 1, 0, 0, 0);
  search.start.value = new Date(next - next.getTimezoneOffset() * 60_000).toISOString().slice(0, 16);
  await Promise.all([loadComputers(), loadBookings()]);
});

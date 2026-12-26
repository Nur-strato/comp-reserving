const search = document.querySelector('#search');
const book = document.querySelector('#book');
const computersBox = document.querySelector('#computers');
const message = document.querySelector('#message');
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
function element(tag, text = '') {
  const node = document.createElement(tag);
  node.textContent = text;
  return node;
}

function select(value) {
  selection = value;
  book.querySelector('button').disabled = !value;
}

async function run(action) {
  message.textContent = '';
  try {
    await action();
  } catch (error) {
    message.textContent = error.message;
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
  for (const pc of computers) {
    if (pc.zone !== zone) {
      zone = pc.zone;
      computersBox.append(element('h3', `${zone}: ${Number(pc.price_per_hour)} som/hour`));
    }
    const button = element('button', pc.number);
    button.className = 'pc';
    button.disabled = !pc.is_free;
    button.title = pc.is_free ? 'Free' : 'Busy';
    button.onclick = () => {
      computersBox.querySelectorAll('.pc').forEach((b) => b.setAttribute('aria-pressed', b === button));
      select({ computerId: pc.id, from, to });
    };
    computersBox.append(button);
  }
}

async function loadBookings() {
  const rows = (await api('/api/bookings')).map((b) => {
    const row = element('tr');
    const time = `${new Date(b.starts_at).toLocaleString()} – ${new Date(b.ends_at).toLocaleTimeString()}`;
    const status = b.status === 'cancelled' ? 'cancelled' : b.is_paid ? 'paid' : 'not paid';
    for (const text of [b.id, b.club, `${b.zone} ${b.computer}`, `${b.customer}, ${b.phone}`,
      time, Number(b.total_price), status]) {
      row.append(element('td', text));
    }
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
    message.textContent = `Booking #${booking.id} created, price: ${Number(booking.total_price)} som`;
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

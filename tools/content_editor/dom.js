const classes = {
  input: "form-control form-control-sm",
  textarea: "form-control form-control-sm",
  select: "form-select form-select-sm",
  button: "btn btn-outline-secondary btn-sm",
};

export function element(tag, text = "") {
  const node = document.createElement(tag);
  node.textContent = text;
  if (classes[tag]) node.className = classes[tag];
  return node;
}

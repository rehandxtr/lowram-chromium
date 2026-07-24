/** {{var}} substitution from active environment */
export function applyEnv(str, env) {
  if (!str || !env) return str || "";
  const vars = env.variables || {};
  return String(str).replace(/\{\{\s*([\w.-]+)\s*\}\}/g, (_, k) => {
    if (Object.prototype.hasOwnProperty.call(vars, k)) return String(vars[k]);
    return `{{${k}}}`;
  });
}

export function defaultEnvironments() {
  return [
    {
      id: "env_local",
      name: "Local",
      variables: { baseUrl: "http://127.0.0.1:8765", token: "" },
    },
    {
      id: "env_staging",
      name: "Staging",
      variables: { baseUrl: "https://staging.example.com", token: "" },
    },
    {
      id: "env_prod",
      name: "Production",
      variables: { baseUrl: "https://api.example.com", token: "" },
    },
  ];
}

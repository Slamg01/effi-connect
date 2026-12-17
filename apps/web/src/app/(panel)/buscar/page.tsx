import { createClient, exigirModulo } from "@/lib/supabase/server";
import { dinero, fechaHora } from "@/lib/formato";
import { infoCuenta } from "@/lib/paises";
import { Panel, TablaScroll, Vacio } from "@/components/ui";

type Fila = {
  cuenta: string;
  guia: string | null;
  nombre_destinatario: string | null;
  telefonos_destinatario: string | null;
  id_destinatario: string | null;
  direccion_destinatario: string | null;
  nombre_ciudad_destinatario: string | null;
  nombre_provincia_destinatario: string | null;
  nombre_transportadora: string | null;
  estado: string | null;
  fecha_trans: string | null;
  valor_recaudo: number | null;
  vigente: boolean | null;
};

export default async function BuscarPage({ searchParams }: PageProps<"/buscar">) {
  await exigirModulo("guias");
  const sp = await searchParams;
  const q = (typeof sp.q === "string" ? sp.q : "").trim();

  let filas: Fila[] = [];
  if (q.length >= 3) {
    const supabase = await createClient();
    const { data } = await supabase.rpc("buscar_cliente", { p_texto: q });
    filas = (data ?? []) as Fila[];
  }

  const detalle =
    q.length < 3
      ? "Escribe al menos 3 letras o números."
      : filas.length === 0
        ? `Sin resultados para “${q}”.`
        : `${filas.length}${filas.length === 200 ? "+" : ""} resultado${filas.length === 1 ? "" : "s"} para “${q}”. Más recientes primero.`;

  return (
    <>
      <div className="pt-6 pb-4">
        <h1 className="font-display text-xl font-semibold tracking-tight">🔍 Buscar cliente</h1>
        <p className="text-sm text-muted mt-1">
          Encuentra un cliente por su número de guía, teléfono, nombre, documento, dirección o ciudad.
        </p>
      </div>

      <Panel titulo="Resultados" detalle={detalle}>
        {q.length < 3 ? (
          <Vacio>Escribe en la lupa del menú (al menos 3 caracteres) para buscar.</Vacio>
        ) : filas.length === 0 ? (
          <Vacio>No encontré ninguna guía con “{q}”. Prueba con otro dato (teléfono, nombre o número de guía).</Vacio>
        ) : (
          <TablaScroll>
            <thead>
              <tr>
                <th>País</th>
                <th>Cliente</th>
                <th>Teléfono</th>
                <th>Documento</th>
                <th>Guía</th>
                <th>Estado</th>
                <th>Ciudad</th>
                <th>Transportadora</th>
                <th className="text-right">Fecha</th>
                <th className="text-right">Recaudo</th>
              </tr>
            </thead>
            <tbody>
              {filas.map((f, i) => (
                <tr key={`${f.cuenta}-${f.guia ?? "s"}-${i}`} className={f.vigente === false ? "opacity-60" : ""}>
                  <td>{infoCuenta(f.cuenta).bandera}</td>
                  <td className="font-medium">
                    {f.nombre_destinatario ?? "—"}
                    {f.vigente === false && <span className="ml-1.5 text-[10px] rounded-full border border-line px-1.5 py-0.5 text-muted">anulada</span>}
                  </td>
                  <td className="num whitespace-nowrap">{f.telefonos_destinatario ?? "—"}</td>
                  <td className="num text-muted whitespace-nowrap">{f.id_destinatario ?? "—"}</td>
                  <td className="font-mono text-xs whitespace-nowrap">{f.guia ?? "—"}</td>
                  <td className="whitespace-nowrap">{f.estado ?? "—"}</td>
                  <td className="text-muted">
                    {f.nombre_ciudad_destinatario ?? "—"}
                    {f.nombre_provincia_destinatario && <span className="text-xs"> · {f.nombre_provincia_destinatario}</span>}
                  </td>
                  <td className="text-muted">{f.nombre_transportadora ?? "—"}</td>
                  <td className="text-right text-muted whitespace-nowrap">{f.fecha_trans ? fechaHora(f.fecha_trans) : "—"}</td>
                  <td className="text-right num whitespace-nowrap">{dinero(f.valor_recaudo, f.cuenta)}</td>
                </tr>
              ))}
            </tbody>
          </TablaScroll>
        )}
      </Panel>
    </>
  );
}

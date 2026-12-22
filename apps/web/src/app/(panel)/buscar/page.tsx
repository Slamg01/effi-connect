import { createClient, exigirModulo } from "@/lib/supabase/server";
import { dinero, fechaHora } from "@/lib/formato";
import { infoCuenta } from "@/lib/paises";
import { Panel, TablaScroll, Vacio } from "@/components/ui";

type Fila = {
  tipo: string; // "Guía" | "Remisión" | "Orden de venta"
  estado: string | null;
  cuenta: string;
  nombre: string | null;
  telefono: string | null;
  documento: string | null;
  guia: string | null;
  pedido: string | null;
  ciudad: string | null;
  provincia: string | null;
  transportadora: string | null;
  fecha: string | null;
  valor: number | null;
  vigente: boolean | null;
};

const CHIP: Record<string, string> = {
  "Guía": "bg-blue/15 text-blue-2",
  "Remisión": "bg-amber/15 text-amber",
  "Orden de venta": "bg-tint/10 text-muted",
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
        : `${filas.length}${filas.length === 200 ? "+" : ""} resultado${filas.length === 1 ? "" : "s"} para “${q}”. Busca en órdenes de venta, remisiones y guías. Más recientes primero.`;

  return (
    <>
      <div className="pt-6 pb-4">
        <h1 className="font-display text-xl font-semibold tracking-tight">🔍 Buscar cliente</h1>
        <p className="text-sm text-muted mt-1">
          Encuentra un pedido en cualquier estado —orden de venta, remisión o guía— por número de guía, número de pedido,
          teléfono, nombre, documento, dirección o ciudad.
        </p>
      </div>

      <Panel titulo="Resultados" detalle={detalle}>
        {q.length < 3 ? (
          <Vacio>Escribe en la lupa del menú (al menos 3 caracteres) para buscar.</Vacio>
        ) : filas.length === 0 ? (
          <Vacio>No encontré nada con “{q}”. Prueba con otro dato (teléfono, nombre, documento o número de pedido/guía).</Vacio>
        ) : (
          <TablaScroll>
            <thead>
              <tr>
                <th>Tipo</th>
                <th>Cliente</th>
                <th>Teléfono</th>
                <th>Documento</th>
                <th>Número</th>
                <th>Estado</th>
                <th>Ciudad</th>
                <th>Transportadora</th>
                <th className="text-right">Fecha</th>
                <th className="text-right">Valor</th>
              </tr>
            </thead>
            <tbody>
              {filas.map((f, i) => (
                <tr key={`${f.cuenta}-${f.tipo}-${f.guia ?? f.pedido ?? "s"}-${i}`} className={f.vigente === false ? "opacity-60" : ""}>
                  <td className="whitespace-nowrap">
                    <span className="inline-flex items-center gap-1">
                      <span>{infoCuenta(f.cuenta).bandera}</span>
                      <span className={`rounded-full px-2 py-0.5 text-[11px] font-semibold ${CHIP[f.tipo] ?? "bg-tint/10 text-muted"}`}>{f.tipo}</span>
                    </span>
                  </td>
                  <td className="font-medium">
                    {f.nombre ?? "—"}
                    {f.vigente === false && <span className="ml-1.5 text-[10px] rounded-full border border-line px-1.5 py-0.5 text-muted">anulada</span>}
                  </td>
                  <td className="num whitespace-nowrap">{f.telefono ?? "—"}</td>
                  <td className="num text-muted whitespace-nowrap">{f.documento ?? "—"}</td>
                  <td className="font-mono text-xs whitespace-nowrap">
                    {f.tipo === "Guía"
                      ? (f.guia ?? "—")
                      : f.pedido
                        ? <span>Pedido {f.pedido}</span>
                        : "—"}
                  </td>
                  <td className="whitespace-nowrap">{f.estado ?? "—"}</td>
                  <td className="text-muted">
                    {f.ciudad ?? "—"}
                    {f.provincia && <span className="text-xs"> · {f.provincia}</span>}
                  </td>
                  <td className="text-muted">{f.transportadora ?? "—"}</td>
                  <td className="text-right text-muted whitespace-nowrap">{f.fecha ? fechaHora(f.fecha) : "—"}</td>
                  <td className="text-right num whitespace-nowrap">{dinero(f.valor, f.cuenta)}</td>
                </tr>
              ))}
            </tbody>
          </TablaScroll>
        )}
      </Panel>
    </>
  );
}

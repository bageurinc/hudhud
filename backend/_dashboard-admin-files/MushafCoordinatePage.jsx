import { useEffect, useRef, useState } from "react";
import {
  Badge, Box, Button, Flex, FormControl, FormLabel, Heading, HStack,
  Input, Select, Stack, Text, useColorModeValue, useToast,
} from "@chakra-ui/react";
import marbotApi from "@/services/marbotApi";

const emptyCoordinate = () => ({
  surah: "", ayah: "", surah_name: "", text: "",
  bounding_box: null, marker_box: null, highlight_boxes: [],
});

const rectStyle = (box, color, fill) => box ? {
  position: "absolute", top: `${box[0] / 10}%`, left: `${box[1] / 10}%`,
  height: `${(box[2] - box[0]) / 10}%`, width: `${(box[3] - box[1]) / 10}%`,
  border: `2px solid ${color}`, background: fill, pointerEvents: "none",
} : {};

export default function MushafCoordinatePage() {
  const toast = useToast();
  const pageBg = useColorModeValue("#FBF7F2", "#1E1B1A");
  const cardBg = useColorModeValue("white", "#2B2523");
  const cardBorder = useColorModeValue("#E5DCD4", "#57463F");
  const textColor = useColorModeValue("#2B2523", "#FBF7F2");
  const mutedTextColor = useColorModeValue("#625550", "#D5C4B9");
  const actionBtnBg = useColorModeValue("white", "#382F2B");
  const actionBtnBorder = useColorModeValue("#D9C9BE", "#68564C");
  const codeBadgeBg = useColorModeValue("#F5E9DF", "#47372F");
  const codeBadgeBorder = useColorModeValue("#E9CDBA", "#765949");
  const codeBadgeColor = useColorModeValue("#81422E", "#F1C4A8");
  const menuBg = useColorModeValue("white", "#382F2B");
  const menuBorder = useColorModeValue("#E5DCD4", "#68564C");
  const menuGroupColor = useColorModeValue("#625550", "#D5C4B9");
  const menuDividerBorder = useColorModeValue("#E9DDD4", "#57463F");
  const errorBg = useColorModeValue("#FCE8E2", "#5C3027");
  const statusStyles = {
    draft: { bg: useColorModeValue("#FFF0D9", "rgba(236,168,67,0.2)"), color: useColorModeValue("#75410D", "#FFD597") },
    published: { bg: useColorModeValue("#E3F3E7", "rgba(56,161,105,0.2)"), color: useColorModeValue("#176638", "#9DE2B6") },
  };
  const [mode, setMode] = useState("tajwid");
  const [sequence, setSequence] = useState(1);
  const [pages, setPages] = useState([]);
  const [records, setRecords] = useState([]);
  const [form, setForm] = useState(emptyCoordinate());
  const [tool, setTool] = useState("bounding_box");
  const [busy, setBusy] = useState(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const dragStart = useRef(null);
  const currentPage = pages.find((page) => page.id === sequence);
  const route = `/mushaf/${mode}/pages/${sequence}/ayahs`;

  useEffect(() => {
    let active = true;
    setPages([]);
    setSequence(1);
    marbotApi.get(`/mushaf/${mode}/pages`)
      .then((result) => { if (active) setPages(result.data || []); })
      .catch(() => { if (active) setError("Daftar halaman gagal dimuat."); });
    return () => { active = false; };
  }, [mode]);

  const loadRecords = async () => {
    setLoading(true);
    setError("");
    try {
      const result = await marbotApi.get(route);
      setRecords(result.data || []);
    } catch (err) {
      setError(err.response?.data?.message || "Koordinat gagal dimuat.");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    let active = true;
    setForm(emptyCoordinate());
    setRecords([]);
    setLoading(true);
    marbotApi.get(route)
      .then((result) => { if (active) { setRecords(result.data || []); setError(""); } })
      .catch(() => { if (active) setError("Koordinat gagal dimuat."); })
      .finally(() => { if (active) setLoading(false); });
    return () => { active = false; };
  }, [route]);

  const selectRecord = (record) => {
    setForm({ ...record, surah: String(record.surah), ayah: String(record.ayah) });
  };

  const point = (event) => {
    const rect = event.currentTarget.getBoundingClientRect();
    return [
      Math.round(Math.max(0, Math.min(1000, (event.clientY - rect.top) / rect.height * 1000))),
      Math.round(Math.max(0, Math.min(1000, (event.clientX - rect.left) / rect.width * 1000))),
    ];
  };

  const beginDraw = (event) => {
    dragStart.current = point(event);
    event.currentTarget.setPointerCapture(event.pointerId);
  };

  const finishDraw = (event) => {
    if (!dragStart.current) return;
    const end = point(event);
    const start = dragStart.current;
    dragStart.current = null;
    const box = [Math.min(start[0], end[0]), Math.min(start[1], end[1]),
      Math.max(start[0], end[0]), Math.max(start[1], end[1])];
    if (box[2] - box[0] < 3 || box[3] - box[1] < 3) return;
    setForm((previous) => tool === "highlight_boxes"
      ? { ...previous, highlight_boxes: [...previous.highlight_boxes, box] }
      : { ...previous, [tool]: box });
  };

  const save = async () => {
    const payload = { ...form, surah: Number(form.surah), ayah: Number(form.ayah),
      surah_name: form.surah_name || currentPage?.surat || "" };
    if (!Number.isInteger(payload.surah) || payload.surah < 1 || payload.surah > 114 ||
        !Number.isInteger(payload.ayah) || payload.ayah < 1 ||
        !payload.bounding_box || !payload.marker_box || !payload.highlight_boxes.length) {
      setError("Isi nomor surah dan ayat, lalu gambar kotak ayat, penanda, dan sorotan.");
      return;
    }
    setBusy(true);
    setError("");
    try {
      await marbotApi.put(route, payload);
      await loadRecords();
      toast({ title: "Draf tersimpan", status: "success" });
    } catch (err) {
      setError(err.response?.data?.message || "Draf gagal disimpan.");
    } finally { setBusy(false); }
  };

  const publish = async () => {
    setBusy(true);
    setError("");
    try {
      await marbotApi.post(`${route}/${form.surah}/${form.ayah}/publish`);
      await loadRecords();
      toast({ title: "Koordinat diterbitkan", status: "success" });
    } catch (err) {
      setError(err.response?.data?.message || "Penerbitan gagal.");
    } finally { setBusy(false); }
  };

  const remove = async (record) => {
    if (!window.confirm(`Hapus ${record.status} QS ${record.surah}:${record.ayah}?`)) return;
    setBusy(true);
    try {
      await marbotApi.delete(`${route}/${record.surah}/${record.ayah}?status=${record.status}`);
      await loadRecords();
      setForm(emptyCoordinate());
    } catch (err) {
      setError(err.response?.data?.message || "Koordinat gagal dihapus.");
    } finally { setBusy(false); }
  };

  const hasDraft = records.some((record) => record.status === "draft" &&
    String(record.surah) === String(form.surah) && String(record.ayah) === String(form.ayah));

  return <Box p={{ base: 4, lg: 6 }} bg={pageBg} minH="100vh" color={textColor}>
    <Flex justify="space-between" align="start" gap={4} wrap="wrap" mb={6}>
      <Box>
        <Heading size="lg">Koordinat Mushaf</Heading>
        <Text mt={1} color={mutedTextColor}>Pilih halaman, gambar area ayat, lalu terbitkan setelah diperiksa.</Text>
      </Box>
      <HStack spacing={3}>
        <Select aria-label="Mode mushaf" value={mode} onChange={(e) => setMode(e.target.value)} bg={menuBg} borderColor={menuBorder} w="180px">
          <option value="tajwid">Tajwid</option><option value="madinah">Madinah</option><option value="indonesia">Indonesia</option>
        </Select>
        <Button aria-label="Entri sebelumnya" size="sm" variant="outline" bg={actionBtnBg} borderColor={actionBtnBorder} isDisabled={sequence <= 1} onClick={() => setSequence(sequence - 1)}>←</Button>
        <Select aria-label="Entri halaman" value={sequence} onChange={(e) => setSequence(Number(e.target.value))} bg={menuBg} borderColor={menuBorder} w="230px">
          {pages.map((page) => <option key={page.id} value={page.id}>#{page.id} · Hal. {page.hal} · {page.surat}</option>)}
        </Select>
        <Button aria-label="Entri berikutnya" size="sm" variant="outline" bg={actionBtnBg} borderColor={actionBtnBorder} isDisabled={sequence >= pages.length} onClick={() => setSequence(sequence + 1)}>→</Button>
      </HStack>
    </Flex>
    {error && <Box role="alert" bg={errorBg} borderRadius="md" p={3} mb={4}>{error}</Box>}
    <Flex gap={6} direction={{ base: "column", xl: "row" }} align="start">
      <Box flex="1" minW={0} bg={cardBg} border="1px solid" borderColor={cardBorder} borderRadius="lg" p={3}>
        <HStack mb={2} justify="space-between"><Text fontWeight="semibold">Pratinjau · {currentPage ? `Halaman ${currentPage.hal}` : "Memuat halaman"}</Text>
          {currentPage && <Badge bg={codeBadgeBg} border="1px solid" borderColor={codeBadgeBorder} color={codeBadgeColor}>Entri #{currentPage.id}</Badge>}</HStack>
        <Box position="relative" width="100%" cursor="crosshair" touchAction="none"
          onPointerDown={beginDraw} onPointerUp={finishDraw} aria-label="Gambar mushaf untuk menggambar koordinat">
          {currentPage && <img src={currentPage.file} alt={`Mushaf halaman ${currentPage.hal}`} style={{ width: "100%", display: "block" }} />}
          {form.bounding_box && <Box style={rectStyle(form.bounding_box, "#2563EB", "#2563EB22")} />}
          {form.marker_box && <Box style={rectStyle(form.marker_box, "#B45309", "#ECA84333")} />}
          {form.highlight_boxes.map((box, index) => <Box key={index} style={rectStyle(box, "#C45135", "#D06A4C33")} />)}
        </Box>
      </Box>
      <Stack spacing={5} w={{ base: "100%", xl: "360px" }} flexShrink={0}>
        <Box bg={cardBg} border="1px solid" borderColor={cardBorder} borderRadius="lg" p={4}>
          <Heading size="sm" mb={3}>Ayat pada halaman ini</Heading>
          {loading ? <Text color={menuGroupColor}>Memuat koordinat…</Text> : records.length === 0
            ? <Text color={menuGroupColor}>Belum ada koordinat. Isi nomor surah dan ayat untuk memulai.</Text>
            : <Stack spacing={2}>{records.map((record) => <Flex key={`${record.surah}:${record.ayah}:${record.status}`} justify="space-between" align="center">
                <Button size="sm" variant="ghost" onClick={() => selectRecord(record)}>QS {record.surah}:{record.ayah}</Button>
                <HStack><Badge bg={statusStyles[record.status]?.bg} color={statusStyles[record.status]?.color}>{record.status}</Badge>
                  <Button size="xs" variant="ghost" colorScheme="red" isDisabled={busy} onClick={() => remove(record)}>Hapus</Button></HStack>
              </Flex>)}</Stack>}
        </Box>
        <Box bg={cardBg} border="1px solid" borderColor={cardBorder} borderRadius="lg" p={4}>
          <Flex justify="space-between" align="center" mb={4}><Heading size="sm">Editor koordinat</Heading>
            <Button size="sm" variant="outline" onClick={() => setForm(emptyCoordinate())}>Ayat baru</Button></Flex>
          <HStack mb={3}>
            <FormControl><FormLabel>Surah</FormLabel><Input type="number" min="1" max="114" value={form.surah} onChange={(e) => setForm({ ...form, surah: e.target.value })} /></FormControl>
            <FormControl><FormLabel>Ayat</FormLabel><Input type="number" min="1" value={form.ayah} onChange={(e) => setForm({ ...form, ayah: e.target.value })} /></FormControl>
          </HStack>
          <FormControl mb={3}><FormLabel>Nama surah</FormLabel><Input value={form.surah_name} placeholder={currentPage?.surat || ""} onChange={(e) => setForm({ ...form, surah_name: e.target.value })} /></FormControl>
          <FormControl mb={3}><FormLabel>Teks Arab (opsional)</FormLabel><Input dir="rtl" value={form.text} onChange={(e) => setForm({ ...form, text: e.target.value })} /></FormControl>
          <FormControl mb={3}><FormLabel>Gambar kotak dengan menyeret pada pratinjau</FormLabel>
            <Select value={tool} onChange={(e) => setTool(e.target.value)}>
              <option value="bounding_box">Area ayat · biru</option><option value="marker_box">Penanda ayat · emas</option>
              <option value="highlight_boxes">Tambah sorotan · terakota</option>
            </Select></FormControl>
          <Box borderTop="1px solid" borderColor={menuDividerBorder} pt={3} mt={3}>
            <Text fontSize="sm" mb={2}>Area: {form.bounding_box?.join(", ") || "belum digambar"}</Text>
            <Text fontSize="sm" mb={2}>Penanda: {form.marker_box?.join(", ") || "belum digambar"}</Text>
            <Text fontSize="sm" mb={3}>Sorotan: {form.highlight_boxes.length} kotak</Text>
          </Box>
          <Button size="sm" variant="outline" mb={4} isDisabled={!form.highlight_boxes.length} onClick={() => setForm({ ...form, highlight_boxes: form.highlight_boxes.slice(0, -1) })}>Urungkan sorotan terakhir</Button>
          <HStack><Button bg="#D06A4C" color="white" _hover={{ bg: "#B75236" }} onClick={save} isLoading={busy}>Simpan draf</Button>
            <Button colorScheme="green" onClick={publish} isDisabled={!hasDraft || busy}>Terbitkan</Button></HStack>
        </Box>
      </Stack>
    </Flex>
  </Box>;
}

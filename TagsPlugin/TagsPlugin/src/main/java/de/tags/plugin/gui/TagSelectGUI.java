package de.tags.plugin.gui;
import de.tags.plugin.TagsPlugin;
import de.tags.plugin.model.Tag;
import de.tags.plugin.util.ColorUtil;
import org.bukkit.Bukkit;
import org.bukkit.Material;
import org.bukkit.enchantments.Enchantment;
import org.bukkit.entity.Player;
import org.bukkit.inventory.*;
import org.bukkit.inventory.meta.ItemMeta;
import java.util.*;
import java.util.stream.Collectors;
public class TagSelectGUI {
    private final TagsPlugin plugin;
    public TagSelectGUI(TagsPlugin plugin) { this.plugin = plugin; }
    public void open(Player player) {
        String title = ColorUtil.colorize(plugin.getConfig().getString("gui.tags-title", "&6Tags"));
        Inventory inv = Bukkit.createInventory(null, 54, title);
        GUIHelper.fillBorder(inv, 54);
        String currentId = plugin.getTagManager().getTagId(player);
        List<Tag> available = plugin.getTagManager().getAvailable(player);
        int[] slots = {10,11,12,13,14,15,16,19,20,21,22,23,24,25,28,29,30,31,32,33,34,37,38,39,40,41,42,43};
        for (int i = 0; i < available.size() && i < slots.length; i++) {
            Tag tag = available.get(i);
            boolean selected = tag.getId().equals(currentId);
            Material mat; try { mat = Material.valueOf(tag.getMaterial()); } catch (Exception e) { mat = Material.PAPER; }
            ItemStack item = new ItemStack(mat);
            ItemMeta meta  = item.getItemMeta();
            if (meta != null) {
                meta.setDisplayName(ColorUtil.colorize(tag.getDisplayName()));
                List<String> lore = new ArrayList<>();
                tag.getLore().forEach(l -> lore.add(ColorUtil.colorize(l)));
                lore.add(""); lore.add(ColorUtil.colorize("&7Tag: &f" + tag.getName())); lore.add("");
                if (selected) {
                    lore.add(ColorUtil.colorize("&a\u2714 Ausgewaehlt"));
                    meta.addEnchant(Enchantment.UNBREAKING, 1, true);
                    meta.addItemFlags(ItemFlag.HIDE_ENCHANTS);
                } else { lore.add(ColorUtil.colorize("&eKlicken zum Auswaehlen")); }
                meta.setLore(lore); item.setItemMeta(meta);
            }
            inv.setItem(slots[i], item);
        }
        inv.setItem(49, GUIHelper.buildItem(currentId != null ? Material.BARRIER : Material.GRAY_STAINED_GLASS_PANE,
            "&cTag entfernen", List.of(currentId != null ? "&eKlicken" : "&7Kein Tag aktiv")));
        inv.setItem(45, GUIHelper.buildItem(Material.ARROW, "&7<< Zurueck", List.of()));
        player.openInventory(inv);
    }
}

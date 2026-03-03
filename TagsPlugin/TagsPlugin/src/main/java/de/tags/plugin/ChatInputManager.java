package de.tags.plugin;
import java.util.*;
public class ChatInputManager {
    private final Map<UUID, String> expecting = new HashMap<>();
    private final Map<UUID, String> data      = new HashMap<>();
    public void expectInput(UUID uuid, String type)         { expecting.put(uuid, type); }
    public boolean isExpecting(UUID uuid, String type)      { return type.equals(expecting.get(uuid)); }
    public void clearInput(UUID uuid)                       { expecting.remove(uuid); }
    public void storeData(UUID uuid, String value)          { data.put(uuid, value); }
    public String getData(UUID uuid)                        { return data.get(uuid); }
    public void clearData(UUID uuid)                        { data.remove(uuid); }
}
